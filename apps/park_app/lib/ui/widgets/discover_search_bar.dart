import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../tokens/tokens.dart';

/// 发现页顶部的搜索入口条（点击进搜索页，不在这里直接输入）。
class DiscoverSearchBar extends StatelessWidget {
  const DiscoverSearchBar({
    super.key,
    required this.onTap,
    this.hint = DiscoveryCopy.searchHint,
  });

  final VoidCallback onTap;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ParkSpacing.lg,
            vertical: ParkSpacing.md,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.search_rounded,
                size: ParkIconSize.md,
                color: scheme.onSurfaceVariant,
              ),
              ParkSpacing.hGapSm,
              Expanded(
                child: Text(
                  hint,
                  maxLines: ParkTextLines.single,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: ParkIconSize.sm,
                color: scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
