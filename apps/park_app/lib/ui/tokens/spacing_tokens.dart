import 'package:flutter/widgets.dart';

/// 间距 Token：4 / 8 / 12 / 16 / 24 / 32（8pt 网格，`SPEC.md` 11.1）。
abstract final class ParkSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// 页面左右安全边距。
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: lg);

  /// 卡片内边距。
  static const EdgeInsets card = EdgeInsets.all(md);

  /// 面板（分组容器）内边距。
  static const EdgeInsets panel = EdgeInsets.all(lg);

  /// 列表行内边距。
  static const EdgeInsets row = EdgeInsets.symmetric(
    horizontal: lg,
    vertical: md,
  );

  /// 纵向堆叠间距。
  static const SizedBox gapXs = SizedBox(height: xs);
  static const SizedBox gapSm = SizedBox(height: sm);
  static const SizedBox gapMd = SizedBox(height: md);
  static const SizedBox gapLg = SizedBox(height: lg);
  static const SizedBox gapXl = SizedBox(height: xl);

  /// 横向间距。
  static const SizedBox hGapXs = SizedBox(width: xs);
  static const SizedBox hGapSm = SizedBox(width: sm);
  static const SizedBox hGapMd = SizedBox(width: md);
  static const SizedBox hGapLg = SizedBox(width: lg);
}
