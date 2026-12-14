import 'image_limits.dart';

/// 一张图纵向切出来的一片。
class ImageSlice {
  const ImageSlice({required this.top, required this.height});

  /// 在原图中的起始行（像素）。
  final int top;

  /// 这一片的高度（像素）。
  final int height;

  int get bottom => top + height;

  @override
  bool operator ==(Object other) =>
      other is ImageSlice && other.top == top && other.height == height;

  @override
  int get hashCode => Object.hash(top, height);

  @override
  String toString() => 'ImageSlice($top, $height)';
}

/// 把 [height] 像素高的图按 [maxSliceHeight]（默认 4000）纵向切片。
///
/// 纯函数：不碰解码器、不碰 UI。切片按顺序首尾相接、总高恰好等于原图高度；
/// 高度 ≤ [maxSliceHeight] 时只返回一片。
List<ImageSlice> planSlices(
  int height, {
  int maxSliceHeight = kMaxSliceHeightPx,
}) {
  if (height <= 0 || maxSliceHeight <= 0) return const <ImageSlice>[];
  if (height <= maxSliceHeight) {
    return <ImageSlice>[ImageSlice(top: 0, height: height)];
  }
  final List<ImageSlice> slices = <ImageSlice>[];
  int top = 0;
  while (top < height) {
    final int remain = height - top;
    final int take = remain < maxSliceHeight ? remain : maxSliceHeight;
    slices.add(ImageSlice(top: top, height: take));
    top += take;
  }
  return slices;
}

/// 切片总高度是否守恒（调试 / 测试用）。
bool slicesCoverHeight(List<ImageSlice> slices, int height) {
  if (height <= 0) return slices.isEmpty;
  if (slices.isEmpty) return false;
  if (slices.first.top != 0) return false;
  int cursor = 0;
  for (final ImageSlice slice in slices) {
    if (slice.top != cursor) return false;
    cursor = slice.bottom;
  }
  return cursor == height;
}
