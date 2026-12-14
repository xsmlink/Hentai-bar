import 'package:material_ui/material_ui.dart';

import '../../domain/models/search_result.dart';
import '../tokens/tokens.dart';
import 'search_result_tile.dart';

/// 一个源的搜索分组：标题行（源名 + 命中数） + 结果；失败只影响这一组。
class SearchGroupSection extends StatelessWidget {
  const SearchGroupSection({
    super.key,
    required this.group,
    this.onOpenHit,
    this.onRetrySource,
  });

  final SourceSearchResult group;
  final ValueChanged<SearchHit>? onOpenHit;

  /// 单源重试（`SourceSearchResult.failed` 时出现）。
  final VoidCallback? onRetrySource;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            ParkSpacing.lg,
            ParkSpacing.md,
            ParkSpacing.lg,
            ParkSpacing.xs,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  group.sourceName,
                  maxLines: ParkTextLines.single,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                group.failed ? '' : '${group.hitCount}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (group.failed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  size: ParkIconSize.sm,
                  color: scheme.error,
                ),
                ParkSpacing.hGapXs,
                Expanded(
                  child: Text(
                    group.hint ?? SearchCopy.sourceFailed,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: onRetrySource,
                  child: const Text(SearchCopy.sourceRetry),
                ),
              ],
            ),
          )
        else
          for (final SearchHit hit in group.hits)
            SearchResultTile(
              hit: hit,
              onTap: onOpenHit == null ? null : () => onOpenHit!(hit),
            ),
      ],
    );
  }
}
