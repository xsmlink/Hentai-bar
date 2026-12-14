import 'package:material_ui/material_ui.dart';

import '../../media/video/player_controller.dart';
import '../tokens/tokens.dart';
import '../widgets/media_player_overlay.dart';

/// 视频播放页：手势层 + 画质 / 字幕菜单 + 倍速 + 下一集（`SPEC.md` 8.3）。
///
/// 只通过 [PlayerController] 抽象操作播放器；换 media_kit 时这一页不动。
class PlayerPage extends StatefulWidget {
  const PlayerPage({
    super.key,
    required this.controller,
    required this.source,
    required this.chapterId,
    this.resumeAt = Duration.zero,
    this.progressSink,
    this.onNextEpisode,
    this.autoPlay = true,
    this.speeds = const <double>[0.5, 1.0, 1.25, 1.5, 2.0],
    this.seekStep = const Duration(seconds: 10),
  });

  final PlayerController controller;
  final VideoSource source;

  /// 进度落库用的章节 id。
  final String chapterId;

  /// 断点续播位置（退出后 `resumeAt` 续播）。
  final Duration resumeAt;
  final ProgressSink? progressSink;
  final VoidCallback? onNextEpisode;
  final bool autoPlay;
  final List<double> speeds;

  /// 左右滑动一次快进 / 快退的秒数。
  final Duration seekStep;

  @override
  State<PlayerPage> createState() => PlayerPageState();
}

class PlayerPageState extends State<PlayerPage> {
  int _lastSavedSecond = -1;
  double _speedBeforeLongPress = 1;
  bool _loaded = false;
  bool _dragOnRightHalf = true;

  PlayerSnapshot get _snapshot => widget.controller.snapshot.value;

  @override
  void initState() {
    super.initState();
    widget.controller.snapshot.addListener(_onSnapshotChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant PlayerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.snapshot.removeListener(_onSnapshotChanged);
      widget.controller.snapshot.addListener(_onSnapshotChanged);
      _loaded = false;
      _load();
    }
  }

  @override
  void dispose() {
    widget.controller.snapshot.removeListener(_onSnapshotChanged);
    super.dispose();
  }

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    await widget.controller.load(widget.source, startAt: widget.resumeAt);
    if (!mounted) return;
    if (widget.autoPlay) await widget.controller.play();
  }

  /// 按秒落库：位置每变一秒就写一次（`SPEC.md` 8.3「进度按秒落库」）。
  void _onSnapshotChanged() {
    final PlayerSnapshot snapshot = _snapshot;
    final int second = snapshot.position.inSeconds;
    if (second == _lastSavedSecond) return;
    _lastSavedSecond = second;
    widget.progressSink?.save(
      chapterId: widget.chapterId,
      seconds: second,
    );
  }

  void _togglePlay() {
    if (_snapshot.playing) {
      widget.controller.pause();
    } else {
      widget.controller.play();
    }
  }

  void _seekBy(Duration delta) {
    final Duration target = _snapshot.position + delta;
    widget.controller.seek(target < Duration.zero ? Duration.zero : target);
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    if (velocity < -200) _seekBy(widget.seekStep);
    if (velocity > 200) _seekBy(-widget.seekStep);
  }

  void _onVerticalDragUpdate(DragUpdateDetails details, double height) {
    final double ratio = height <= 0 ? 0 : details.delta.dy / height;
    if (_dragOnRightHalf) {
      widget.controller.setVolume((_snapshot.volume - ratio).clamp(0.0, 1.0));
    } else {
      widget.controller
          .setBrightness((_snapshot.brightness - ratio).clamp(0.0, 1.0));
    }
  }

  void _onLongPressStart() {
    _speedBeforeLongPress = _snapshot.speed;
    widget.controller.setSpeed(2);
  }

  void _onLongPressEnd() {
    widget.controller.setSpeed(_speedBeforeLongPress);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double height = constraints.maxHeight;
          return ValueListenableBuilder<PlayerSnapshot>(
            valueListenable: widget.controller.snapshot,
            builder: (BuildContext context, PlayerSnapshot snapshot, _) {
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ColoredBox(
                    color: theme.colorScheme.surfaceContainerLowest,
                    child: Center(
                      child: Text(
                        snapshot.buffering ? '缓冲中…' : '播放画面',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onInverseSurface,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onDoubleTap: _togglePlay,
                    onLongPressStart: (_) => _onLongPressStart(),
                    onLongPressEnd: (_) => _onLongPressEnd(),
                    onHorizontalDragEnd: _onHorizontalDragEnd,
                    onVerticalDragStart: (DragStartDetails details) {
                      _dragOnRightHalf =
                          details.localPosition.dx > constraints.maxWidth / 2;
                    },
                    onVerticalDragUpdate: (DragUpdateDetails details) =>
                        _onVerticalDragUpdate(details, height),
                    child: const SizedBox.expand(),
                  ),
                  // 亮度遮罩：手势层调的就是这一层。
                  IgnorePointer(
                    child: ColoredBox(
                      color: theme.colorScheme.surfaceContainerLowest
                          .withValues(alpha: (1 - snapshot.brightness) * 0.6),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(ParkSpacing.lg),
                      child: Column(
                        children: <Widget>[
                          IconButton(
                            tooltip: '返回',
                            alignment: Alignment.centerLeft,
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back_rounded),
                            color: theme.colorScheme.onInverseSurface,
                          ),
                          Expanded(
                            child: MediaPlayerControls(
                              snapshot: snapshot,
                              title: widget.source.title,
                              onPlayPause: _togglePlay,
                              onSeek: widget.controller.seek,
                              speeds: widget.speeds,
                              onSpeed: widget.controller.setSpeed,
                              qualities: widget.source.streams
                                  .map((VideoStreamOption option) => option.label)
                                  .toList(growable: false),
                              onQuality: widget.controller.setQuality,
                              subtitles: widget.source.subtitles,
                              onSubtitle: widget.controller.setSubtitle,
                              onNext: widget.onNextEpisode,
                              onRetry: _load,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
