/// 图片管线的硬上限（`SPEC.md` 8.1 第 3 / 6 条）。
library;

/// 超长图按 4000 px 纵向切片渲染。
const int kMaxSliceHeightPx = 4000;

/// 单张图解码后内存上限：80 MB。
const int kMaxDecodedImageBytes = 80 * 1024 * 1024;

/// 默认解码目标宽度（手机屏宽量级），避免原图整张进内存。
const int kDefaultDecodeTargetWidth = 720;

/// 图片缓存默认预算：LRU 2 GB。
const int kDefaultImageCacheBytes = 2 * 1024 * 1024 * 1024;

/// 单张图超出内存上限时抛出（上层转成人话，不把上限数字丢给用户）。
class ImageLimitException implements Exception {
  const ImageLimitException({
    required this.bytes,
    required this.limitBytes,
  });

  final int bytes;
  final int limitBytes;

  @override
  String toString() =>
      'ImageLimitException($bytes B > $limitBytes B)：单图解码超出上限';
}
