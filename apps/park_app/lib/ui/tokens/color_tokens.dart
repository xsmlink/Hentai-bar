import 'package:material_ui/material_ui.dart';

/// 色值的唯一出处（`SPEC.md` 11.1「组件内禁止魔法数」）。
///
/// 规则：`lib/ui/**` 与 `lib/app/**` 里不允许出现 `Color(0x…)`；
/// 语义色一律从 `Theme.of(context).colorScheme` 派生，只有「种子」与
/// 「骨架屏 / 阴影」这类无法从 ColorScheme 推出的常量放在这里。
abstract final class ParkColors {
  // ---- 6 套强调色预设的 seed（靛青 / 黛青 / 苔绿 / 绛紫 / 琥珀 / 石墨）----
  static const Color indigo = Color(0xFF4C6FFF);
  static const Color tealInk = Color(0xFF2C5F63);
  static const Color moss = Color(0xFF5B7A45);
  static const Color violet = Color(0xFF7A3F68);
  static const Color amber = Color(0xFFB87A1E);
  static const Color graphite = Color(0xFF5C6470);

  // ---- 背景基色：对齐 HentaiPark 的纯黑底 + 分层灰面 ----
  static const Color darkBase = Color(0xFF000000);
  static const Color lightBase = Color(0xFFF5F6F8);

  /// 深色下的分层：卡片面 / 悬停面 / 描边 / 次要文字。
  /// 首页截图里层次就靠这三档灰 + 1px 描边撑起来，不用阴影。
  static const Color darkSurface = Color(0xFF121214);
  static const Color darkSurfaceHigh = Color(0xFF1B1B1F);
  static const Color darkOutline = Color(0xFF2A2A2F);
  static const Color darkTextSecondary = Color(0xFF9A9AA0);

  /// 浅色下的分层（主体用浅色）：白卡片 + 浅灰底 + 细描边。
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEDEFF3);
  static const Color lightOutline = Color(0xFFE3E6EA);
  static const Color lightTextSecondary = Color(0xFF6B7280);

  /// 评分/热度这类强调色（截图里是暖黄）。
  static const Color rating = Color(0xFFE9B949);

  // ---- 骨架屏的两档亮度 ----
  static const Color skeletonBaseDark = Color(0x1FFFFFFF);
  static const Color skeletonHighlightDark = Color(0x33FFFFFF);
  static const Color skeletonBaseLight = Color(0x14000000);
  static const Color skeletonHighlightLight = Color(0x24000000);

  // ---- 浮层阴影（卡片不用阴影，用描边）----
  static const Color overlayShadow = Color(0x66000000);

  /// 阅读器/看图模式的全屏底色与控件蒙层（刻意纯黑，避免图片周围泛灰）。
  static const Color readerBackdrop = Color(0xFF000000);
  static const Color readerChrome = Color(0x73000000);

  static Color skeletonBase(Brightness brightness) =>
      brightness == Brightness.dark ? skeletonBaseDark : skeletonBaseLight;

  static Color skeletonHighlight(Brightness brightness) =>
      brightness == Brightness.dark
          ? skeletonHighlightDark
          : skeletonHighlightLight;
}
