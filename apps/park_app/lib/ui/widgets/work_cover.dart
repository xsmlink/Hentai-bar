import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import '../format/media_label.dart';
import '../tokens/tokens.dart';

/// 作品封面占位图。
///
/// P3 不接图片管线（`park_media` 的缓存与解码在后续阶段），这里用与强调色同源的
/// 渐变 + 标题首字做占位；[Work.cover] 的加载交给媒体管线，UI 不碰网络。
class WorkCover extends StatelessWidget {
  const WorkCover({
    super.key,
    required this.work,
    this.showKind = true,
    this.borderRadius = ParkRadius.coverBorder,
  });

  final Work work;
  final bool showKind;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String initial = work.title.isEmpty
        ? '?'
        : String.fromCharCode(work.title.runes.first);

    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              scheme.primaryContainer,
              scheme.secondaryContainer,
            ],
          ),
        ),
        child: Stack(
          children: <Widget>[
            Center(
              child: Text(
                initial,
                style: theme.textTheme.displaySmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            if (showKind)
              Positioned(
                left: ParkSpacing.sm,
                bottom: ParkSpacing.sm,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: ParkRadius.pillBorder,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ParkSpacing.sm,
                      vertical: ParkSpacing.xs,
                    ),
                    child: Text(
                      mediaKindLabel(work.mediaKind),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
