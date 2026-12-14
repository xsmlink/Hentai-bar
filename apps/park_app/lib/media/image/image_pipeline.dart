import 'dart:ui' as ui;

import 'package:park_media/park_media.dart'
    show CropInsets, detectInsets;

import 'image_cache.dart';
import 'image_decoder.dart';
import 'image_limits.dart';
import 'image_slicer.dart';

/// 一张「可以画了」的图：尺寸、切片、裁边量与来源（命中缓存 / 新解码）。
class PreparedImage {
  const PreparedImage({
    required this.key,
    required this.width,
    required this.height,
    required this.bytes,
    required this.insets,
    required this.slices,
    required this.fromCache,
    this.raster,
  });

  final String key;
  final int width;
  final int height;
  final int bytes;
  final CropInsets insets;
  final List<ImageSlice> slices;
  final bool fromCache;

  /// 已解码位图；为空时页面画占位（合成解码器 / 尚未解码）。
  final ui.Image? raster;

  /// 裁边后实际显示宽（像素）。
  int get displayWidth => insets.cropWidth(width);

  /// 裁边后实际显示高（像素）。
  int get displayHeight => insets.cropHeight(height);

  /// 显示宽高比，UI 直接拿去铺版。
  double get aspectRatio => displayHeight <= 0 ? 1 : displayWidth / displayHeight;

  @override
  String toString() =>
      'PreparedImage($key, ${displayWidth}x$displayHeight, insets=$insets, '
      'slices=${slices.length}, cache=$fromCache)';
}

/// 图片管线：缓存 → 解码 → 80 MB/张 上限 → 4000 px 切片 → 裁白边。
///
/// 只做判定与编排，解码器由外部注入（`SPEC.md` 8.1 第 3 条要求 isolate 解码，
/// 那是解码器实现的事；这里保证调用方不重复解码、不越过上限）。
class ImagePipeline {
  ImagePipeline({
    required this.decoder,
    MediaImageCache? cache,
    this.targetWidth = kDefaultDecodeTargetWidth,
    this.cropMargins = true,
  }) : cache = cache ?? MemoryLruImageCache();

  final ImageDecoder decoder;
  final MediaImageCache cache;
  final int? targetWidth;

  /// 智能裁白边开关（`SPEC.md` 8.1 第 7 条，默认开）。
  bool cropMargins;

  int _decodeCount = 0;
  int _cacheHits = 0;

  /// 位图单独放一份（几何进 LRU 缓存，位图跟着这张图片走）。
  final Map<String, ui.Image> _rasters = <String, ui.Image>{};

  int get decodeCount => _decodeCount;
  int get cacheHits => _cacheHits;

  /// 预备一张图。相同 [key] 命中缓存时不再解码。
  Future<PreparedImage> prepare({
    required String key,
    required String url,
    Map<String, String>? headers,
  }) async {
    CachedImage? cached = cache.get(key);
    bool fromCache = true;
    if (cached == null) {
      fromCache = false;
      final DecodedImage decoded = await decoder.decode(
        ImageDecodeRequest(url: url, headers: headers, targetWidth: targetWidth),
      );
      if (decoded.bytes > kMaxDecodedImageBytes) {
        throw ImageLimitException(
          bytes: decoded.bytes,
          limitBytes: kMaxDecodedImageBytes,
        );
      }
      final ui.Image? raster = decoded.raster;
      if (raster != null) _rasters[key] = raster;
      final CropInsets rawInsets = decoded.lumaScan == null
          ? CropInsets.zero
          : detectInsets(decoded.lumaScan!);
      final List<ImageSlice> slices = planSlices(decoded.height);
      cached = CachedImage(
        key: key,
        width: decoded.width,
        height: decoded.height,
        bytes: decoded.bytes,
        insets: rawInsets,
        sliceCount: slices.length,
      );
      cache.put(cached);
      _decodeCount += 1;
    } else {
      _cacheHits += 1;
    }

    final List<ImageSlice> slices = cached.sliceCount == 1
        ? <ImageSlice>[ImageSlice(top: 0, height: cached.height)]
        : planSlices(cached.height);
    return PreparedImage(
      key: key,
      width: cached.width,
      height: cached.height,
      bytes: cached.bytes,
      insets: cropMargins ? cached.insets : CropInsets.zero,
      slices: slices,
      fromCache: fromCache,
      raster: _rasters[key],
    );
  }
}
