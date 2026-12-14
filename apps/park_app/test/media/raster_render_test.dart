import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/media/image/image_decoder.dart';
import 'package:park_app/media/image/image_pipeline.dart';
import 'package:park_app/media/image/image_slicer.dart';
import 'package:park_app/media/image/network_image_decoder.dart';
import 'package:park_app/ui/widgets/media_page_tile.dart';
import 'package:park_media/park_media.dart' show CropInsets;

import '../support/harness.dart';

/// 造一张真位图（测试里不读文件、不联网）。
Future<ui.Image> makeImage(int width, int height) {
  final Completer<ui.Image> done = Completer<ui.Image>();
  final Uint8List pixels = Uint8List.fromList(
    List<int>.generate(width * height * 4, (int i) => 255),
  );
  ui.decodeImageFromPixels(pixels, width, height, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}

/// 假解码器：返回带位图的 DecodedImage（模拟真实下载解码的结果）。
class _RasterDecoder implements ImageDecoder {
  _RasterDecoder(this.image);

  final ui.Image image;

  @override
  Future<DecodedImage> decode(ImageDecodeRequest request) async => DecodedImage(
        width: image.width,
        height: image.height,
        bytes: image.width * image.height * 4,
        raster: image,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('管线把位图带出来：PreparedImage.raster 不为空，缓存命中仍有图', () async {
    final ui.Image img = await makeImage(8, 20);
    final ImagePipeline pipeline = ImagePipeline(decoder: _RasterDecoder(img));

    final PreparedImage first = await pipeline.prepare(
      key: 'k1',
      url: 'https://example.invalid/1.jpg',
    );
    expect(first.raster, isNotNull);
    expect(first.raster!.width, 8);
    expect(first.fromCache, isFalse);

    final PreparedImage second = await pipeline.prepare(
      key: 'k1',
      url: 'https://example.invalid/1.jpg',
    );
    expect(second.fromCache, isTrue);
    expect(second.raster, isNotNull, reason: '缓存命中也要能画图');
    expect(pipeline.decodeCount, 1);
  });

  testWidgets('有真实位图时页面不再画占位文字', (WidgetTester tester) async {
    useTallSurface(tester);
    // 图像解码走引擎真实异步：必须在 runAsync 里做，否则 testWidgets 的假时钟不会推进它
    final ui.Image img = (await tester.runAsync(() => makeImage(6, 12)))!;

    final PreparedImage withRaster = PreparedImage(
      key: 'a',
      width: 6,
      height: 12,
      bytes: 6 * 12 * 4,
      insets: CropInsets.zero,
      slices: <ImageSlice>[ImageSlice(top: 0, height: 12)],
      fromCache: false,
      raster: img,
    );

    // 只断言结构与占位逻辑，不做真实绘制：合成位图在 flutter_tester 里直接绘制
    // 会让子进程被 SIGTERM（渲染层问题，不是产品逻辑），真机渲染放到 APK 里验。
    await pumpParkPage(
      tester,
      Scaffold(body: MediaPageTile(image: withRaster, pageNumber: 1)),
    );
    await tester.pump();
    expect(find.text('P1'), findsNothing);
    expect(MediaPageTile.displayHeightOf(withRaster), 12);
  });

  test('NetworkImageDecoder 对非 http 地址直接报 E_PARSE（不发请求）', () async {
    final NetworkImageDecoder decoder = NetworkImageDecoder();
    await expectLater(
      decoder.decode(const ImageDecodeRequest(url: 'synthetic://page/1')),
      throwsA(isA<ParkError>().having((ParkError e) => e.code, 'code', ErrorCode.parse)),
    );
  });
}
