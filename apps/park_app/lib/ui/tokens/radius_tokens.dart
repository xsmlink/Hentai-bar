import 'package:flutter/widgets.dart';

/// 圆角 Token：卡片 12 / 按钮 10 / 封面 8 / 面板 16（`SPEC.md` 11.1）。
abstract final class ParkRadius {
  static const double card = 12;
  static const double button = 10;
  static const double cover = 8;
  static const double panel = 16;
  static const double pill = 999;

  static const BorderRadius cardBorder = BorderRadius.all(Radius.circular(card));
  static const BorderRadius buttonBorder =
      BorderRadius.all(Radius.circular(button));
  static const BorderRadius coverBorder =
      BorderRadius.all(Radius.circular(cover));
  static const BorderRadius panelBorder =
      BorderRadius.all(Radius.circular(panel));
  static const BorderRadius pillBorder =
      BorderRadius.all(Radius.circular(pill));
}
