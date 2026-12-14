/// 字号与行高 Token（`SPEC.md` 11.1）。
///
/// 组件不直接写 `fontSize:` / `height:`，一律用 `Theme.of(context).textTheme.*`
/// （由 `buildParkTheme` 用这里的常量装配）；需要单独构造样式时才引用本文件。
abstract final class ParkFontSize {
  /// 辅助信息（标签、时间、页脚）。
  static const double aux = 11;

  /// 正文小（列表副标题、说明）。
  static const double bodySmall = 13;

  /// 正文。
  static const double body = 15;

  /// 标题（页面小节、卡片标题）。
  static const double title = 17;

  /// 大标题（AppBar、分组标题）。
  static const double headline = 22;

  /// 封面标题 / 空态标题。
  static const double display = 30;
}

/// 行高 Token：正文 1.5；阅读器 1.7–1.9 可调（`SPEC.md` 11.1）。
abstract final class ParkLineHeight {
  static const double body = 1.5;
  static const double readerMin = 1.7;
  static const double readerMax = 1.9;

  /// 把设置里的行高夹到合法区间，避免历史数据把排版撑坏。
  static double clampReader(double value) =>
      value < readerMin ? readerMin : (value > readerMax ? readerMax : value);
}

/// 字重 Token。
abstract final class ParkFontWeight {
  static const int regular = 400;
  static const int medium = 500;
  static const int semibold = 600;
  static const int bold = 700;
}
