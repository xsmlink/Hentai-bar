import 'dart:ui' as ui;

import 'package:park_media/park_media.dart' show BorderScan;

/// 一次解码请求：只描述「渲染需要什么」，不关心传输方式。
///
/// [headers] 原样透传给解码器（`SPEC.md` 8.1 第 1 条「保留 headers」）；
/// 传输层（网络 / 磁盘 / fixture）由注入的 [ImageDecoder] 自己决定。
class ImageDecodeRequest {
  const ImageDecodeRequest({
    required this.url,
    this.headers,
    this.targetWidth,
  });

  final String url;
  final Map<String, String>? headers;

  /// 解码目标宽度（像素）。为空表示按原图解码。
  final int? targetWidth;

  @override
  String toString() => 'ImageDecodeRequest($url, w=$targetWidth)';
}

/// 解码结果：尺寸 + 解码后占用字节 + 可选的亮度采样（供裁白边判定）。
///
/// 解码器负责给出**真实**的 [bytes]（RGBA 通常是 `width * height * 4`）；
/// 管线用它对 80 MB/张 的上限做判断（`SPEC.md` 8.1 第 3 条）。
class DecodedImage {
  const DecodedImage({
    required this.width,
    required this.height,
    required this.bytes,
    this.lumaScan,
    this.raster,
  });

  final int width;
  final int height;
  final int bytes;

  /// 逐行 / 逐列亮度采样；为空时视为「不裁边」。
  final BorderScan? lumaScan;

  /// 已解码的位图（真实解码器给；合成解码器为 null，页面画占位）。
  /// 归调用方（图片管线/缓存）负责 `dispose()`。
  final ui.Image? raster;

  @override
  String toString() => 'DecodedImage(${width}x$height, $bytes B)';
}

/// 可注入的解码器（`SPEC.md` 8.1 第 3 条：isolate 内 `instantiateImageCodec`）。
///
/// 真实实现放在网络/平台插件所在的层；测试与本地预览用
/// [SyntheticImageDecoder]，这样 widget 测试不需要真图片解码。
abstract interface class ImageDecoder {
  Future<DecodedImage> decode(ImageDecodeRequest request);
}

/// 合成解码器：不发网络、不碰 IO，按参数返回固定尺寸的「图」。
///
/// 参数 [whiteBorderRatio] > 0 时，会生成四周泛白的亮度采样，
/// 让 `park_media.detectInsets` 真的裁出边来（用于裁白边开关的测试）。
class SyntheticImageDecoder implements ImageDecoder {
  SyntheticImageDecoder({
    this.width = 720,
    this.height = 1080,
    this.whiteBorderRatio = 0,
    this.bytesPerPixel = 4,
    this.failure,
  });

  /// 目标宽度（模拟 `instantiateImageCodec(targetWidth)` 的缩放结果）。
  final int width;
  final int height;

  /// 四周白边占比（0–0.2），0 表示没有白边。
  final double whiteBorderRatio;
  final int bytesPerPixel;

  /// 非空时 `decode` 直接抛这个错误（模拟解码失败）。
  final Object? failure;

  /// 收到过的请求（断言 headers 透传 / 预加载窗口用）。
  final List<ImageDecodeRequest> requests = <ImageDecodeRequest>[];

  @override
  Future<DecodedImage> decode(ImageDecodeRequest request) async {
    requests.add(request);
    final Object? error = failure;
    if (error != null) throw error;

    final int targetWidth = request.targetWidth ?? width;
    final double scale = targetWidth / width;
    final int w = targetWidth;
    final int h = (height * scale).round();

    return DecodedImage(
      width: w,
      height: h,
      bytes: w * h * bytesPerPixel,
      lumaScan: whiteBorderRatio <= 0
          ? null
          : _whiteBorderScan(w, h, whiteBorderRatio),
    );
  }

  static BorderScan _whiteBorderScan(int width, int height, double ratio) {
    // 采样数不需要等于像素数：取 100 个采样点，按比例把两头抹成白色。
    const int samples = 100;
    final int band = (samples * ratio).round().clamp(1, samples ~/ 2);
    final List<double> rows = <double>[
      for (int i = 0; i < samples; i++) i < band || i >= samples - band ? 1 : 0.2,
    ];
    final List<double> cols = List<double>.of(rows);
    return BorderScan(rows: rows, cols: cols, width: width, height: height);
  }
}
