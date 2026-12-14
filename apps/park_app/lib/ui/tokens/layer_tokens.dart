import 'package:flutter/widgets.dart';

/// 层级与描边 Token（`SPEC.md` 11.1「层级：背景 / 表面 / 表面+1 / 描边；
/// 阴影只用于浮层，卡片用描边不用阴影」）。
abstract final class ParkLayers {
  /// 描边宽度（1 物理像素为基准，不随缩放变粗）。
  static const double hairline = 1;

  /// 卡片 / 面板描边。
  static const BorderSide border = BorderSide(width: hairline);

  /// 浮层阴影：卡片不用，只有对话框 / 菜单 / 底部面板用。
  static const double overlayBlur = 24;
  static const double overlayOffsetY = 8;
  static const double overlaySpread = 0;
  static const double overlayOpacity = 0.35;

  /// 浮层阴影。
  static List<BoxShadow> overlayShadow(Color color) => <BoxShadow>[
        BoxShadow(
          color: color.withValues(alpha: overlayOpacity),
          blurRadius: overlayBlur,
          offset: const Offset(0, overlayOffsetY),
          spreadRadius: overlaySpread,
        ),
      ];

  /// 封面 / 缩略图相对尺寸比例（相对卡片宽度）。
  static const double coverAspect = 3 / 4;
}
