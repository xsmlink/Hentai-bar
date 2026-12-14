import 'package:flutter/animation.dart';

/// 动效 Token（`SPEC.md` 11.1）：页面 220 ms `easeOutCubic`；
/// 列表进入 180 ms 淡入 + 上移 8 dp；骨架屏 shimmer 1.2 s 循环。
abstract final class ParkMotion {
  static const Duration page = Duration(milliseconds: 220);
  static const Curve pageCurve = Curves.easeOutCubic;

  static const Duration list = Duration(milliseconds: 180);
  static const Curve listCurve = Curves.easeOutCubic;

  /// 列表进入时的上移距离（dp）。
  static const double listLift = 8;

  /// 页面进入时的位移比例（相对视口高度，约 8 dp）。
  static const double pageSlideFraction = 0.012;

  static const Duration shimmer = Duration(milliseconds: 1200);

  /// 骨架屏延迟出现：短于此时间的加载不显示骨架，避免闪烁（`SPEC.md` 11.2）。
  static const Duration skeletonDelay = Duration(milliseconds: 400);

  /// 状态切换（开关、选中）的过渡。
  static const Duration toggle = Duration(milliseconds: 140);
}
