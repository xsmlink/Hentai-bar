/// 网格与行布局 Token（组件不写列数 / 比例字面量）。
abstract final class ParkGrid {
  /// 书架网格列数。
  static const int shelfColumns = 2;

  /// 书架网格单元宽高比：封面 3:4 + 一行标题 + 一行辅助。
  static const double shelfAspectRatio = 0.62;

  /// 列表行封面宽度。
  static const double rowCoverWidth = 64;
  static const double rowCoverHeight = 80;
}
