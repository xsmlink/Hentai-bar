import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 顶部筛选胶囊（对齐 HentaiPark：「全部域 / 全部站点 / 全部分类」+ 下拉箭头）。
///
/// 只负责长得对；点开的选择面板由调用方给，避免把业务塞进组件。
class ParkFilterPill extends StatelessWidget {
  const ParkFilterPill({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  /// 左侧小标题（如「全部域」）。
  final String label;

  /// 当前选中值（如「全部」「Komiic」）。
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    return InkWell(
      borderRadius: ParkRadius.pillBorder,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: ParkSpacing.md,
          vertical: ParkSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: ParkRadius.pillBorder,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (value.isNotEmpty && value != label) ...<Widget>[
              SizedBox(width: ParkSpacing.xs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ],
            SizedBox(width: ParkSpacing.xs),
            Icon(Icons.arrow_drop_down, size: ParkIconSize.sm, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
