import 'package:material_ui/material_ui.dart';

import '../../domain/models/search_result.dart';
import '../tokens/tokens.dart';

/// 搜索历史 chips（本地内存，可一键清空）。
class SearchHistoryChips extends StatelessWidget {
  const SearchHistoryChips({
    super.key,
    required this.items,
    required this.onSelect,
    required this.onClear,
  });

  final List<String> items;
  final ValueChanged<String> onSelect;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  SearchCopy.historyTitle,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (items.isNotEmpty)
                TextButton(
                  onPressed: onClear,
                  child: const Text(SearchCopy.historyClear),
                ),
            ],
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: ParkSpacing.sm),
              child: Text(
                SearchCopy.historyEmpty,
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            Wrap(
              spacing: ParkSpacing.sm,
              runSpacing: ParkSpacing.xs,
              children: <Widget>[
                for (final String item in items)
                  ActionChip(
                    label: Text(item),
                    onPressed: () => onSelect(item),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
