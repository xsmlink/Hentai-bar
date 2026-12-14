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
          ),
        const Spacer(),
        // 进度条（照参考截图：细条 + 半透明轨道）
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: snapshot.progress,
            onChanged: (double value) => onSeek(
              Duration(milliseconds: (snapshot.duration.inMilliseconds * value).round()),
            ),
          ),
        ),
        ParkSpacing.gapXs,
        // 底部两个胶囊工具条（左：播放与控制 + 时间；右：倍速·画质·字幕·下一集）
        Row(
          children: <Widget>[
            _Capsule(
              scheme: scheme,
              children: <Widget>[
                _iconButton(
                  scheme,
                  size: ParkIconSize.lg,
                  icon: snapshot.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: snapshot.playing ? '暂停' : '播放',
                  onPressed: onPlayPause,
                ),
                _iconButton(
                  scheme,
                  icon: Icons.replay_10_rounded,
                  tooltip: '后退 10 秒',
                  onPressed: () => onSeek(_shift(snapshot.position, -10, snapshot.duration)),
                ),
                _iconButton(
                  scheme,
                  icon: Icons.forward_10_rounded,
                  tooltip: '前进 10 秒',
                  onPressed: () => onSeek(_shift(snapshot.position, 10, snapshot.duration)),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: ParkSpacing.sm),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // 位置与总长分成两个 Text：样式一致，且便于按时间断言
                      Text(formatPlayerTime(snapshot.position),
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface)),
                      Text(' / ',
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface)),
                      Text(formatPlayerTime(snapshot.duration),
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface)),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            _Capsule(
              scheme: scheme,
              children: <Widget>[
                PopupMenuButton<double>(
                  tooltip: '倍速',
                  initialValue: snapshot.speed,
                  onSelected: onSpeed,
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<double>>[
                    for (final double speed in speeds)
                      PopupMenuItem<double>(value: speed, child: Text('${speed}x')),
                  ],
                  child: _Chip(label: '${snapshot.speed}x', scheme: scheme),
                ),
                if (qualities.isNotEmpty)
                  PopupMenuButton<String>(
                    tooltip: '画质',
                    initialValue: snapshot.quality,
                    onSelected: onQuality,
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                      for (final String quality in qualities)
                        PopupMenuItem<String>(value: quality, child: Text(quality)),
                    ],
                    child: _Chip(label: snapshot.quality ?? qualities.first, scheme: scheme),
                  ),
                if (subtitles.isNotEmpty)
                  PopupMenuButton<SubtitleOption?>(
                    tooltip: '字幕',
                    onSelected: onSubtitle,
                    itemBuilder: (BuildContext context) => <PopupMenuEntry<SubtitleOption?>>[
                      const PopupMenuItem<SubtitleOption?>(value: null, child: Text('关闭字幕')),
                      for (final SubtitleOption option in subtitles)
                        PopupMenuItem<SubtitleOption?>(value: option, child: Text(option.label)),
                    ],
                    child: _Chip(label: snapshot.subtitle?.label ?? '字幕', scheme: scheme),
                  ),
                if (onNext != null)
                  TextButton(
                    onPressed: onNext,
                    style: TextButton.styleFrom(foregroundColor: scheme.onInverseSurface),
                    child: const Text('下一集'),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// 快进/快退后夹在 [0, duration] 内。
  static Duration _shift(Duration position, int seconds, Duration duration) {
    final int target = position.inSeconds + seconds;
    final int max = duration.inSeconds;
    final int clamped = target < 0 ? 0 : (max > 0 && target > max ? max : target);
    return Duration(seconds: clamped);
  }

  Widget _iconButton(
    ColorScheme scheme, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    double size = ParkIconSize.md,
  }) =>
      IconButton(
        iconSize: size,
        tooltip: tooltip,
        onPressed: onPressed,
        color: scheme.onInverseSurface,
        icon: Icon(icon),
      );
}

/// 播放器底部的半透明胶囊容器（照参考截图的两个工具条）。
class _Capsule extends StatelessWidget {
  const _Capsule({required this.scheme, required this.children});

  final ColorScheme scheme;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: ParkRadius.pillBorder,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: ParkSpacing.xs),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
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
