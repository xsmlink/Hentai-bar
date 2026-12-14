/// 漫画「智能裁白边」的纯函数判定（`SPEC.md` 8.1 第 7 条）。
///
/// 输入不是图片，而是**亮度采样**：调用方负责把图缩到一维亮度曲线（每行/每列一个 0–1 均值），
/// 这里只做「从边向内扫、连续够宽才裁」的判定。这样判定逻辑可以在没有解码器、没有 IO 的环境里单测。
library;

import 'dart:math' as math;

/// 默认亮度阈值：像素均值 ≥ 0.92 视为「白」（`SPEC.md` 8.1）。
const double kDefaultCropThreshold = 0.92;

/// 默认最小裁切带宽度：占该边尺寸的 3%（`SPEC.md` 8.1）。
const double kDefaultCropMinBandRatio = 0.03;

/// 默认最少连续行/列数：抗单行噪点（`SPEC.md` 8.1「连续 3 行/列」）。
const int kDefaultCropMinStill = 3;

/// 一张图的四条边亮度采样。
///
/// - [rows]：逐行平均亮度，0–1，从上到下；[height] 是像素总高。
/// - [cols]：逐列平均亮度，0–1，从左到右；[width] 是像素总宽。
///
/// 采样数可以少于像素数（下采样），但不能多于：判定按 `min(采样数, 像素数)` 扫描。
class BorderScan {
  const BorderScan({
    required this.rows,
    required this.cols,
    required this.width,
    required this.height,
  });

  /// 逐行亮度（0–1）。
  final List<double> rows;

  /// 逐列亮度（0–1）。
  final List<double> cols;

  /// 图像像素宽。
  final int width;

  /// 图像像素高。
  final int height;

  @override
  String toString() =>
      'BorderScan(${rows.length}x${cols.length} samples, ${width}x$height px)';
}

/// 四条边要裁掉的像素数。
class CropInsets {
  const CropInsets({
    this.top = 0,
    this.bottom = 0,
    this.left = 0,
    this.right = 0,
  });

  /// 全 0：不裁。
  static const CropInsets zero = CropInsets();

  final int top;
  final int bottom;
  final int left;
  final int right;

  bool get isZero => top == 0 && bottom == 0 && left == 0 && right == 0;

  /// 裁完后的宽度，至少 1 px（`SPEC.md` 8.1：全白图不许裁成 0 尺寸）。
  int cropWidth(int width) => math.max(1, width - left - right);

  /// 裁完后的高度，至少 1 px。
  int cropHeight(int height) => math.max(1, height - top - bottom);

  @override
  bool operator ==(Object other) =>
      other is CropInsets &&
      other.top == top &&
      other.bottom == bottom &&
      other.left == left &&
      other.right == right;

  @override
  int get hashCode => Object.hash(top, bottom, left, right);

  @override
  String toString() =>
      'CropInsets(top: $top, bottom: $bottom, left: $left, right: $right)';
}

/// 从四条边向内扫，返回要裁掉的像素数（`SPEC.md` 8.1 第 7 条）。
///
/// 判定：从某条边向内，连续 [minStillRows] 行/列（且不少于边长的 [minBandRatio]）亮度都 ≥
/// [threshold] 才裁这一条边；否则该边不裁。默认 0.92 / 3% / 3 行，与规格一致。
///
/// 边界：
/// - `enabled: false` → 全 0（设置页关掉智能裁白边）；
/// - 全白 → 保留 1 行/列，不裁到 0 尺寸；
/// - 全黑 → 全 0；
/// - 采样数与像素数不一致 → 按两者较小值扫描，多出的像素不动。
CropInsets detectInsets(
  BorderScan scan, {
  double threshold = kDefaultCropThreshold,
  double minBandRatio = kDefaultCropMinBandRatio,
  int minStillRows = kDefaultCropMinStill,
  bool enabled = true,
}) {
  if (!enabled) return CropInsets.zero;

  final double white = threshold.isNaN ? kDefaultCropThreshold : _clamp01(threshold);
  final double ratio = minBandRatio.isNaN ? 0 : _clamp01(minBandRatio);
  final int minStill = minStillRows < 1 ? 1 : minStillRows;

  final int rowPixels = math.min(scan.rows.length, math.max(0, scan.height));
  final int colPixels = math.min(scan.cols.length, math.max(0, scan.width));

  final int neededRows = math.max<int>(minStill, (rowPixels * ratio).ceil());
  final int neededCols = math.max<int>(minStill, (colPixels * ratio).ceil());

  var top = _leading(scan.rows, rowPixels, white);
  var bottom = _trailing(scan.rows, rowPixels, top, white);
  var left = _leading(scan.cols, colPixels, white);
  var right = _trailing(scan.cols, colPixels, left, white);

  if (top < neededRows) top = 0;
  if (bottom < neededRows) bottom = 0;
  if (left < neededCols) left = 0;
  if (right < neededCols) right = 0;

  final rowFit = _fit(top, bottom, scan.height);
  final colFit = _fit(left, right, scan.width);
  return CropInsets(
    top: rowFit.$1,
    bottom: rowFit.$2,
    left: colFit.$1,
    right: colFit.$2,
  );
}

/// 开头连续为白的行数（最多 [limit]）。
int _leading(List<double> samples, int limit, double threshold) {
  var count = 0;
  while (count < limit && _isWhite(samples[count], threshold)) {
    count++;
  }
  return count;
}

/// 结尾连续为白的行数（不与开头已扫描的 [taken] 行重叠）。
int _trailing(List<double> samples, int limit, int taken, double threshold) {
  var count = 0;
  while (count < limit - taken && _isWhite(samples[limit - 1 - count], threshold)) {
    count++;
  }
  return count;
}

bool _isWhite(double value, double threshold) =>
    !value.isNaN && value >= threshold;

/// 两条边加起来不许吃光整个维度：至少留 1 px。
(int, int) _fit(int head, int tail, int total) {
  final int size = math.max(0, total);
  final int allowed = math.max(0, size - 1);
  final int sum = head + tail;
  if (sum <= allowed) return (head, tail);
  if (sum == 0) return (0, 0);
  final int headKept = (head * allowed) ~/ sum;
  return (headKept, allowed - headKept);
}

double _clamp01(double value) => value.clamp(0.0, 1.0).toDouble();
