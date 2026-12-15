import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 分组面板：标题 + 一组行。卡片 / 面板用描边不用阴影（`SPEC.md` 11.1）。
class SectionPanel extends StatelessWidget {
  const SectionPanel({
    super.key,
    required this.title,
    required this.children,
    this.action,
  });

  final String title;
  final List<Widget> children;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<Widget> content = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) content.add(ParkSpacing.gapXs);
      content.add(children[i]);
    }

    // 分组标题在卡片**外面**（对齐 HentaiPark 的设置/我的页：标题 + 一张圆角卡）。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(
            left: ParkSpacing.xs,
            bottom: ParkSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: ParkRadius.panelBorder,
            border: Border.fromBorderSide(
              BorderSide(color: scheme.outlineVariant, width: ParkLayers.hairline),
            ),
          ),
          child: Padding(
            padding: ParkSpacing.panel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: content,
            ),
          ),
        ),
      ],
    );
  }
}

/// 面板里的一行：左侧标题 + 说明，右侧控件。
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.label,
    this.description,
    this.trailing,
  });

  final String label;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ParkSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: theme.textTheme.bodyLarge),
                if (description != null) ...<Widget>[
                  ParkSpacing.gapXs,
                  Text(description!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            ParkSpacing.hGapSm,
            trailing!,
          ],
        ],
      ),
    );
  }
}
