import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/media/image/image_cache.dart';
import 'package:park_app/media/image/image_decoder.dart';
import 'package:park_app/media/image/image_limits.dart';
import 'package:park_app/media/image/image_pipeline.dart';
import 'package:park_app/media/image/image_slicer.dart';

void main() {
  group('切片（SPEC 8.1-3：超长图按 4000 px 纵向切片）', () {
    test('不足 4000 px 只切一片', () {
      final List<ImageSlice> slices = planSlices(1200);
      expect(slices.length, 1);
      expect(slices.single.height, 1200);
      expect(slicesCoverHeight(slices, 1200), isTrue);
    });

    test('8000 px 切成两片且首尾相接', () {
      final List<ImageSlice> slices = planSlices(8000);
      expect(slices.length, 2);
      expect(slices.map((ImageSlice s) => s.height).toList(), <int>[4000, 4000]);
      expect(slicesCoverHeight(slices, 8000), isTrue);
    });

    test('非整除高度不丢像素', () {
      final List<ImageSlice> slices = planSlices(9001);
      expect(slices.length, 3);
      expect(slices.last.bottom, 9001);
      expect(slicesCoverHeight(slices, 9001), isTrue);
      for (final ImageSlice slice in slices) {
        expect(slice.height, lessThanOrEqualTo(kMaxSliceHeightPx));
      }
    });

    test('非法高度返回空表', () {
      expect(planSlices(0), isEmpty);
      expect(planSlices(-4), isEmpty);
    });
  });

  group('管线', () {
    test('headers 透传，解码一次后命中缓存', () async {
      final SyntheticImageDecoder decoder = SyntheticImageDecoder();
      final ImagePipeline pipeline =
          ImagePipeline(decoder: decoder, targetWidth: null);

      final PreparedImage first = await pipeline.prepare(
        key: 'src/work/ch/0',
        url: 'page-0',
        headers: <String, String>{'Referer': 'https://example.invalid/read'},
      );
      final PreparedImage second = await pipeline.prepare(
        key: 'src/work/ch/0',
        url: 'page-0',
      );

      expect(decoder.requests.length, 1);
      expect(decoder.requests.single.headers?['Referer'],
          'https://example.invalid/read');
      expect(first.fromCache, isFalse);
      expect(second.fromCache, isTrue);
      expect(pipeline.decodeCount, 1);
      expect(pipeline.cacheHits, 1);
    });

    test('单图超过 80 MB 直接拒绝', () async {
      // 6000 x 4000 x 4 B = 96 MB。
      final SyntheticImageDecoder decoder =
          SyntheticImageDecoder(width: 6000, height: 4000);
      final ImagePipeline pipeline =
          ImagePipeline(decoder: decoder, targetWidth: null);

      await expectLater(
        pipeline.prepare(key: 'big', url: 'big'),
        throwsA(isA<ImageLimitException>()),
      );
      expect(pipeline.cache.bytesUsed, 0);
    });

    test('裁白边：开关关闭后复用缓存，不重新解码', () async {
      final SyntheticImageDecoder decoder =
          SyntheticImageDecoder(whiteBorderRatio: 0.08);
      final ImagePipeline pipeline =
          ImagePipeline(decoder: decoder, targetWidth: null);

      final PreparedImage cropped =
          await pipeline.prepare(key: 'p0', url: 'p0');
      expect(cropped.insets.isZero, isFalse);
      expect(cropped.displayHeight, lessThan(cropped.height));
      expect(cropped.displayWidth, lessThan(cropped.width));

      pipeline.cropMargins = false;
      final PreparedImage uncropped =
          await pipeline.prepare(key: 'p0', url: 'p0');
      expect(uncropped.insets.isZero, isTrue);
      expect(uncropped.displayHeight, uncropped.height);
      expect(decoder.requests.length, 1);
    });

    test('LRU 按字节预算淘汰', () async {
      final MemoryLruImageCache cache =
          MemoryLruImageCache(budgetBytes: 40 * 1024 * 1024);
      // 每张 720 x 1080 x 4 ≈ 3.1 MB，放 20 张必然淘汰。
      final ImagePipeline pipeline = ImagePipeline(
        decoder: SyntheticImageDecoder(),
        cache: cache,
      );
      for (int i = 0; i < 20; i++) {
        await pipeline.prepare(key: 'p$i', url: 'p$i');
      }
      expect(cache.bytesUsed, lessThanOrEqualTo(40 * 1024 * 1024));
      expect(cache.evictions, greaterThan(0));
      expect(cache.length, lessThan(20));
    });

    test('200 页连读：每张不越 80 MB、缓存不越预算、切片不越 4000 px', () async {
      final MemoryLruImageCache cache =
          MemoryLruImageCache(budgetBytes: 16 * 1024 * 1024);
      final SyntheticImageDecoder decoder =
          SyntheticImageDecoder(width: 720, height: 1080);
      final ImagePipeline pipeline =
          ImagePipeline(decoder: decoder, cache: cache);

      int maxBytes = 0;
      int maxSlice = 0;
      for (int i = 0; i < 200; i++) {
        final PreparedImage image =
            await pipeline.prepare(key: 'p$i', url: 'p$i');
        maxBytes = image.bytes > maxBytes ? image.bytes : maxBytes;
        for (final ImageSlice slice in image.slices) {
          maxSlice = slice.height > maxSlice ? slice.height : maxSlice;
        }
      }

      expect(decoder.requests.length, 200);
      expect(maxBytes, lessThanOrEqualTo(kMaxDecodedImageBytes));
      expect(maxSlice, lessThanOrEqualTo(kMaxSliceHeightPx));
      expect(cache.bytesUsed, lessThanOrEqualTo(16 * 1024 * 1024));
      expect(cache.evictions, greaterThan(0));
    });

    test('解码失败向上抛，不写缓存', () async {
      final ImagePipeline pipeline = ImagePipeline(
        decoder: SyntheticImageDecoder(failure: StateError('boom')),
      );
      await expectLater(
        pipeline.prepare(key: 'x', url: 'x'),
        throwsA(isA<StateError>()),
      );
      expect(pipeline.cache.bytesUsed, 0);
    });
  });
}
