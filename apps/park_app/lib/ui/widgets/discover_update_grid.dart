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
      itemBuilder: (BuildContext context, int index) {
        final DiscoveryItem item = items[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap == null ? null : () => onTap!(item),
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
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        ParkSpacing.gapXs,
                        Text(
                          item.latestText ?? item.work.latest ?? '',
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const Spacer(),
                        Text(
                          item.sourceName,
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
