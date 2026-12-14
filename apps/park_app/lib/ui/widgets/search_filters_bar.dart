import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart' show MediaKind;

import '../../domain/models/search_result.dart';
import '../../domain/models/source_entry.dart';
import '../format/media_label.dart';
import '../tokens/tokens.dart';

/// 搜索筛选条：媒体 / 源 / 排序。
class SearchFiltersBar extends StatelessWidget {
  const SearchFiltersBar({
    super.key,
    required this.sources,
    required this.filters,
    required this.onChanged,
  });

  final List<SourceEntry> sources;
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                ChoiceChip(
                  label: const Text(SearchCopy.allMedia),
                  selected: filters.mediaKind == null,
                  onSelected: (bool _) =>
                      onChanged(filters.withMediaKind(null)),
                ),
                for (final MediaKind kind in MediaKind.values) ...<Widget>[
                  ParkSpacing.hGapSm,
                  ChoiceChip(
                    label: Text(mediaKindLabel(kind)),
                    selected: filters.mediaKind == kind,
                    onSelected: (bool _) =>
                        onChanged(filters.withMediaKind(kind)),
                  ),
                ],
              ],
            ),
          ),
          ParkSpacing.gapSm,
          Row(
            children: <Widget>[
              Icon(
                Icons.source_outlined,
                size: ParkIconSize.sm,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              ParkSpacing.hGapXs,
              Text(SearchCopy.filterSource, style: theme.textTheme.bodySmall),
              ParkSpacing.hGapXs,
              Flexible(
                child: DropdownButton<String?>(
                  value: filters.sourceId,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(SearchCopy.allSources),
                    ),
                    for (final SourceEntry source in sources)
                      DropdownMenuItem<String?>(
                        value: source.id,
                        child: Text(source.name),
                      ),
                  ],
                  onChanged: (String? id) =>
                      onChanged(filters.withSource(id)),
                ),
              ),
              const Spacer(),
              Icon(
                Icons.sort_rounded,
                size: ParkIconSize.sm,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              ParkSpacing.hGapXs,
              Text(SearchCopy.filterSort, style: theme.textTheme.bodySmall),
              ParkSpacing.hGapXs,
              DropdownButton<SearchSort>(
                value: filters.sort,
                isDense: true,
                underline: const SizedBox.shrink(),
                items: <DropdownMenuItem<SearchSort>>[
                  for (final SearchSort sort in SearchSort.values)
                    DropdownMenuItem<SearchSort>(
                      value: sort,
                      child: Text(sort.label),
                    ),
                ],
                onChanged: (SearchSort? sort) {
                  if (sort == null) return;
                  onChanged(filters.withSort(sort));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
