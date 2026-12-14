import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../tokens/tokens.dart';

/// 榜单：编号 + 标题 + 热度。
class DiscoverRankingList extends StatelessWidget {
  const DiscoverRankingList({super.key, required this.items, this.onTap});

  final List<DiscoveryItem> items;
  final ValueChanged<DiscoveryItem>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      children: <Widget>[
        for (final DiscoveryItem item in items)
          InkWell(
            onTap: onTap == null ? null : () => onTap!(item),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ParkSpacing.lg,
                vertical: ParkSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: ParkSpacing.xl,
                    child: Text(
                      '${item.rank ?? 0}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: (item.rank ?? 99) <= 3
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ParkSpacing.hGapMd,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.work.title,
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          item.sourceName,
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  ParkSpacing.hGapSm,
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.local_fire_department_outlined,
                        size: ParkIconSize.sm,
                        color: scheme.onSurfaceVariant,
                      ),
                      ParkSpacing.hGapXs,
                      Text(
                        formatHeat(item.heat ?? 0),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
