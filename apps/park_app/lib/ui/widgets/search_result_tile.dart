import 'package:material_ui/material_ui.dart';

import '../../domain/models/search_result.dart';
import '../format/media_label.dart';
import '../tokens/tokens.dart';
import 'work_cover.dart';

/// 一条搜索结果（分组视图与合并视图共用）。
class SearchResultTile extends StatelessWidget {
  const SearchResultTile({super.key, required this.hit, this.onTap});

  static const double _thumbWidth = 56;
  static const double _thumbHeight = 72;

  final SearchHit hit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ParkSpacing.lg,
          vertical: ParkSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: _thumbWidth,
              height: _thumbHeight,
              child: WorkCover(work: hit.work, showKind: false),
            ),
            ParkSpacing.hGapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    hit.work.title,
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  ParkSpacing.gapXs,
                  Text(
                    <String>[
                      mediaKindLabel(hit.mediaKind),
                      if (hit.work.author != null) hit.work.author!,
                      hit.sourceName,
                    ].join(' · '),
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                  if (hit.latestText != null)
                    Text(
                      hit.latestText!,
                      maxLines: ParkTextLines.single,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: ParkIconSize.md,
              color: theme.colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}
