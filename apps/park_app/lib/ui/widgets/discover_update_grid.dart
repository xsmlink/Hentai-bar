import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../tokens/tokens.dart';
import 'work_cover.dart';

/// 「最新更新」两列网格。
class DiscoverUpdateGrid extends StatelessWidget {
  const DiscoverUpdateGrid({super.key, required this.items, this.onTap});

  final List<DiscoveryItem> items;
  final ValueChanged<DiscoveryItem>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      padding: ParkSpacing.page,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ParkGrid.shelfColumns,
        mainAxisSpacing: ParkSpacing.md,
        crossAxisSpacing: ParkSpacing.md,
        childAspectRatio: ParkGrid.shelfAspectRatio,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int index) =>
          cardFor(context, items[index], () => onTap?.call(items[index])),
    );
  }

  /// 单张「最新更新」卡；发现页的站点货架行（横滑）也用它，保证卡片样式只有一份。
  ///
  /// [showSource] 为 false 时不显示源名——货架行头已经写明是哪个源，卡片上再写一遍是噪音。
  static Widget cardFor(BuildContext context, DiscoveryItem item, VoidCallback? onTap, {bool showSource = true}) {
    {
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: ParkLayers.coverAspect,
                  child: WorkCover(work: item.work),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      ParkSpacing.md,
                      ParkSpacing.sm,
                      ParkSpacing.md,
                      ParkSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.work.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        ParkSpacing.gapXs,
                        // 标签只放前两个：卡片窄，多了会挤掉标题
                        if (item.work.tags.isNotEmpty)
                          Wrap(
                            spacing: ParkSpacing.xs,
                            children: <Widget>[
                              for (final String tag in item.work.tags.take(2))
                                _MiniTag(text: tag),
                            ],
                          ),
                        const Spacer(),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                item.latestText ?? item.work.latest ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                            if (showSource)
                              Text(
                                item.sourceName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }
}

/// 卡片上的小标签（描边圆角，和 HentaiPark 作品卡一致）。
class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: ParkSpacing.sm, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant, width: ParkLayers.hairline),
        borderRadius: ParkRadius.pillBorder,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
      ),
    );
  }
}
