import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 阅读器顶栏：标题 + 右侧动作（目录 / 裁白边 / 字号）。
class MediaReaderTopBar extends StatelessWidget {
  const MediaReaderTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ParkSpacing.md,
            vertical: ParkSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: ParkTextLines.single,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: ParkTextLines.single,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// 阅读器底栏：进度文本 + 上一章 / 下一章。
class MediaReaderBottomBar extends StatelessWidget {
  const MediaReaderBottomBar({
    super.key,
    required this.progressLabel,
    this.onPrevious,
    this.onNext,
    this.previousLabel = '上一章',
    this.nextLabel = '下一章',
  });

  final String progressLabel;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final String previousLabel;
  final String nextLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ParkSpacing.md,
            vertical: ParkSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              TextButton(
                onPressed: onPrevious,
                child: Text(previousLabel),
              ),
              const Spacer(),
              Text(progressLabel, style: theme.textTheme.bodySmall),
              const Spacer(),
              TextButton(
                onPressed: onNext,
                child: Text(nextLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
