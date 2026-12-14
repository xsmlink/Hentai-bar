import 'package:material_ui/material_ui.dart';

import '../../media/video/player_controller.dart';
import '../tokens/tokens.dart';

/// 把秒数格式化成 `mm:ss` / `h:mm:ss`（播放器内部用，和下载/历史的时间格式无关）。
String formatPlayerTime(Duration value) {
  final int total = value.inSeconds < 0 ? 0 : value.inSeconds;
  final int hours = total ~/ 3600;
  final int minutes = (total % 3600) ~/ 60;
  final int seconds = total % 60;
  final String two = seconds.toString().padLeft(2, '0');
  if (hours <= 0) return '${minutes.toString().padLeft(2, '0')}:$two';
  return '$hours:${minutes.toString().padLeft(2, '0')}:$two';
}

/// 播放器 HUD：播放/暂停、进度、倍速、画质、字幕、下一集。
///
/// 只读 [PlayerSnapshot] 发事件；手势层在播放页里，二者不互相依赖。
class MediaPlayerControls extends StatelessWidget {
  const MediaPlayerControls({
    super.key,
    required this.snapshot,
    required this.title,
    required this.onPlayPause,
    required this.onSeek,
    required this.speeds,
    required this.onSpeed,
    required this.qualities,
    required this.onQuality,
    required this.subtitles,
    required this.onSubtitle,
    this.onNext,
    this.onRetry,
  });

  final PlayerSnapshot snapshot;
  final String title;
  final VoidCallback onPlayPause;
  final ValueChanged<Duration> onSeek;
  final List<double> speeds;
  final ValueChanged<double> onSpeed;
  final List<String> qualities;
  final ValueChanged<String> onQuality;
  final List<SubtitleOption> subtitles;
  final ValueChanged<SubtitleOption?> onSubtitle;
  final VoidCallback? onNext;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String? error = snapshot.errorText;

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                maxLines: ParkTextLines.single,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onInverseSurface,
                ),
              ),
            ),
            if (qualities.isNotEmpty)
              PopupMenuButton<String>(
                tooltip: '画质',
                initialValue: snapshot.quality,
                onSelected: onQuality,
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  for (final String quality in qualities)
                    PopupMenuItem<String>(
                      value: quality,
                      child: Text(quality),
                    ),
                ],
                child: _Chip(
                  label: snapshot.quality ?? qualities.first,
                  scheme: scheme,
                ),
              ),
            ParkSpacing.hGapSm,
            PopupMenuButton<SubtitleOption?>(
              tooltip: '字幕',
              onSelected: onSubtitle,
              itemBuilder: (BuildContext context) =>
                  <PopupMenuEntry<SubtitleOption?>>[
                const PopupMenuItem<SubtitleOption?>(
                  value: null,
                  child: Text('关闭字幕'),
                ),
                for (final SubtitleOption option in subtitles)
                  PopupMenuItem<SubtitleOption?>(
                    value: option,
                    child: Text(option.label),
                  ),
              ],
              child: _Chip(
                label: snapshot.subtitle?.label ?? '字幕',
                scheme: scheme,
              ),
            ),
          ],
        ),
        const Spacer(),
        if (error != null)
          Padding(
            padding: ParkSpacing.page,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onInverseSurface,
                  ),
                ),
                if (onRetry != null) ...<Widget>[
                  ParkSpacing.gapSm,
                  FilledButton(onPressed: onRetry, child: const Text('重试')),
                ],
              ],
            ),
          )
        else
          IconButton.filledTonal(
            iconSize: ParkIconSize.lg,
            tooltip: snapshot.playing ? '暂停' : '播放',
            onPressed: onPlayPause,
            icon: Icon(
              snapshot.playing
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
            ),
          ),
        const Spacer(),
        Row(
          children: <Widget>[
            Text(
              formatPlayerTime(snapshot.position),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onInverseSurface,
              ),
            ),
            Expanded(
              child: Slider(
                value: snapshot.progress,
                onChanged: (double value) => onSeek(
                  Duration(
                    milliseconds:
                        (snapshot.duration.inMilliseconds * value).round(),
                  ),
                ),
              ),
            ),
            Text(
              formatPlayerTime(snapshot.duration),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onInverseSurface,
              ),
            ),
          ],
        ),
        Row(
          children: <Widget>[
            PopupMenuButton<double>(
              tooltip: '倍速',
              initialValue: snapshot.speed,
              onSelected: onSpeed,
              itemBuilder: (BuildContext context) => <PopupMenuEntry<double>>[
                for (final double speed in speeds)
                  PopupMenuItem<double>(
                    value: speed,
                    child: Text('${speed}x'),
                  ),
              ],
              child: _Chip(
                label: '${snapshot.speed}x',
                scheme: scheme,
              ),
            ),
            const Spacer(),
            if (onNext != null)
              TextButton.icon(
                onPressed: onNext,
                icon: const Icon(
                  Icons.skip_next_rounded,
                  size: ParkIconSize.md,
                ),
                label: const Text('下一集'),
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onInverseSurface,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.scheme});

  final String label;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: ParkRadius.pillBorder,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ParkSpacing.sm,
          vertical: ParkSpacing.xs,
        ),
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}
