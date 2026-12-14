import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../tokens/tokens.dart';
import 'work_cover.dart';

/// 「继续看」横滑卡片：封面 + 标题 + 进度。
class DiscoverContinueRow extends StatelessWidget {
  const DiscoverContinueRow({super.key, required this.items, this.onTap});

  /// 横滑卡片尺寸（组件内常量，避免散落的字面量）。
  static const double _cardWidth = 112;
  static const double _coverHeight = 128;

  final List<DiscoveryItem> items;
  final ValueChanged<DiscoveryItem>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: _coverHeight + 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: ParkSpacing.page,
        itemCount: items.length,
        separatorBuilder: (BuildContext context, int index) =>
            ParkSpacing.hGapMd,
        itemBuilder: (BuildContext context, int index) {
          final DiscoveryItem item = items[index];
          return SizedBox(
            width: _cardWidth,
            child: InkWell(
              borderRadius: ParkRadius.cardBorder,
              onTap: onTap == null ? null : () => onTap!(item),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: _cardWidth,
                    height: _coverHeight,
                    child: WorkCover(work: item.work, showKind: false),
                  ),
                  ParkSpacing.gapXs,
                  Text(
                    item.work.title,
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  ParkSpacing.gapXs,
                  ClipRRect(
                    borderRadius: ParkRadius.pillBorder,
                    child: LinearProgressIndicator(value: item.progress),
                  ),
                  ParkSpacing.gapXs,
                  Text(
                    item.progressLabel ?? item.latestText ?? '',
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
