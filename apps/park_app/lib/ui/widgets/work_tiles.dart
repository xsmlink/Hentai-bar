import 'package:material_ui/material_ui.dart';

import '../../domain/models/library_entry.dart';
import '../tokens/tokens.dart';
import 'work_cover.dart';

/// 收藏按钮：图标 + 状态，点击后把「切换」交给上层（仓库调用在 app 层）。
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.favorite,
    required this.onPressed,
    this.compact = false,
  });

  final bool favorite;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      isSelected: favorite,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      iconSize: compact ? ParkIconSize.sm : ParkIconSize.md,
      tooltip: favorite ? '取消收藏' : '收藏',
      icon: Icon(
        favorite ? Icons.bookmark : Icons.bookmark_border,
        color: favorite
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// 书架网格卡片。
class WorkGridCard extends StatelessWidget {
  const WorkGridCard({
    super.key,
    required this.entry,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  final LibraryEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 1 / ParkLayers.coverAspect,
              child: WorkCover(work: entry.work),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ParkSpacing.md,
                ParkSpacing.sm,
                ParkSpacing.sm,
                ParkSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          entry.work.title,
                          maxLines: ParkTextLines.title,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        ParkSpacing.gapXs,
                        Text(
                          entry.progressLabel ?? entry.work.author ?? '',
                          maxLines: ParkTextLines.single,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FavoriteButton(
                    favorite: entry.favorite,
                    onPressed: onToggleFavorite,
                    compact: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 书架列表行（也用于最近阅读）。
class WorkListRow extends StatelessWidget {
  const WorkListRow({
    super.key,
    required this.entry,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  final LibraryEntry entry;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(ParkSpacing.md),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: ParkGrid.rowCoverWidth,
                height: ParkGrid.rowCoverHeight,
                child: WorkCover(
                  work: entry.work,
                  showKind: false,
                  borderRadius: ParkRadius.coverBorder,
                ),
              ),
              ParkSpacing.hGapMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.work.title,
                      maxLines: ParkTextLines.single,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    ParkSpacing.gapXs,
                    Text(
                      <String>[
                        if (entry.work.author != null) entry.work.author!,
                        if (entry.progressLabel != null) entry.progressLabel!,
                      ].join(' · '),
                      maxLines: ParkTextLines.title,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FavoriteButton(
                favorite: entry.favorite,
                onPressed: onToggleFavorite,
                compact: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
