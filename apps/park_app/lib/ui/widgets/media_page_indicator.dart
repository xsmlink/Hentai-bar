import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 阅读器里的悬浮信息条（页号 / 章节名 / 进度）。
///
/// 组件只吃文本：不认媒体类型，也不碰任何数据源。
class MediaPageIndicator extends StatelessWidget {
  const MediaPageIndicator({
    super.key,
    required this.label,
    this.detail,
    this.icon,
  });

  final String label;
  final String? detail;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: ParkRadius.pillBorder,
        border: Border.fromBorderSide(
          BorderSide(color: scheme.outlineVariant, width: ParkLayers.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ParkSpacing.md,
          vertical: ParkSpacing.sm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: ParkIconSize.sm, color: scheme.onSurfaceVariant),
              ParkSpacing.hGapXs,
            ],
            Text(label, style: theme.textTheme.bodySmall),
            if (detail != null) ...<Widget>[
              ParkSpacing.hGapXs,
              Text(
                detail!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
