import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart' as vp;

import 'player_controller.dart';

/// `video_player` 适配器（`SPEC.md` 1.1：v1.0 先用 video_player 顶）。
///
/// 只在这里出现平台插件；页面永远只看到 [PlayerController]。
/// 换 media_kit 时新写一个实现即可，调用方零改动。
class VideoPlayerAdapter implements PlayerController {
  VideoPlayerAdapter();

  final ValueNotifier<PlayerSnapshot> _snapshot =
      ValueNotifier<PlayerSnapshot>(const PlayerSnapshot());

  vp.VideoPlayerController? _player;
  VideoSource? _source;

  /// 当前适配器持有的底层控制器（测试断言 / 调试用）。
  vp.VideoPlayerController? get player => _player;

  @override
  ValueListenable<PlayerSnapshot> get snapshot => _snapshot;

  @override
  Future<void> load(VideoSource source, {Duration startAt = Duration.zero}) async {
    await _release();
    _source = source;

    final VideoStreamOption? stream = source.streamFor(source.defaultQuality);
    if (stream == null) {
      _snapshot.value = const PlayerSnapshot(errorText: '这一集没有可播放的地址。');
      return;
    }

    final vp.VideoPlayerController player = vp.VideoPlayerController.networkUrl(
      Uri.parse(stream.url),
      httpHeaders: stream.headers ?? const <String, String>{},
      videoPlayerOptions: vp.VideoPlayerOptions(mixWithOthers: false),
    );
    await player.initialize();
    if (startAt > Duration.zero) {
      await player.seekTo(startAt);
    }
    player.addListener(_sync);
    _player = player;
    _snapshot.value = _snapshot.value.copyWith(
      duration: player.value.duration,
      position: player.value.position,
      quality: stream.label,
      buffering: false,
    );
  }

  @override
  Future<void> play() async {
    await _player?.play();
    _sync();
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
    _sync();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player?.seekTo(position);
    _sync();
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player?.setPlaybackSpeed(speed);
    _sync();
  }

  @override
  Future<void> setVolume(double volume) async {
    final double clamped = volume.clamp(0.0, 1.0).toDouble();
    await _player?.setVolume(clamped);
    _sync();
  }

  @override
  Future<void> setBrightness(double value) async {
    // 亮度由页面手势层的遮罩实现；播放器本身不处理。
    _snapshot.value = _snapshot.value.copyWith(
      brightness: value.clamp(0.0, 1.0).toDouble(),
    );
  }

  @override
  Future<void> setQuality(String qualityLabel) async {
    final VideoSource? source = _source;
    if (source == null) return;
    final Duration resumeAt = _snapshot.value.position;
    final String? quality = source.streamFor(qualityLabel)?.label;
    await load(source, startAt: resumeAt);
    if (quality != null) {
      _snapshot.value = _snapshot.value.copyWith(quality: quality);
    }
  }

  @override
  Future<void> setSubtitle(SubtitleOption? subtitle) async {
    // 外挂字幕由 vp 的 closedCaptionFile 承接；v1.0 先记录选择，播放层后续接。
    _snapshot.value = subtitle == null
        ? _snapshot.value.copyWith(clearSubtitle: true)
        : _snapshot.value.copyWith(subtitle: subtitle);
  }

  void _sync() {
    final vp.VideoPlayerController? player = _player;
    if (player == null) return;
    final vp.VideoPlayerValue value = player.value;
    _snapshot.value = _snapshot.value.copyWith(
      playing: value.isPlaying,
      buffering: value.isBuffering,
      position: value.position,
      duration: value.duration,
      volume: value.volume,
      speed: value.playbackSpeed,
      completed: value.duration > Duration.zero &&
          value.position >= value.duration,
      errorText: value.hasError ? '这一集暂时播放不了，换一集试试。' : null,
    );
  }

  Future<void> _release() async {
    final vp.VideoPlayerController? player = _player;
    if (player == null) return;
    player.removeListener(_sync);
    await player.dispose();
    _player = null;
  }

  @override
  Future<void> dispose() async {
    await _release();
    _snapshot.dispose();
  }
}
