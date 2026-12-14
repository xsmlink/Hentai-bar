import 'package:flutter/foundation.dart';
import 'package:park_protocol/park_protocol.dart' show Subtitle, VideoStream;

/// 一条可选画质（`SPEC.md` 8.3「画质」：按 streams[].quality 列出）。
class VideoStreamOption {
  const VideoStreamOption({
    required this.label,
    required this.url,
    required this.format,
    this.headers,
  });

  factory VideoStreamOption.fromStream(VideoStream stream) => VideoStreamOption(
        label: stream.quality?.isNotEmpty == true ? stream.quality! : '自适应',
        url: stream.url,
        format: stream.type,
        headers: stream.headers?.map(
          (String key, Object? value) => MapEntry<String, String>(key, '${value ?? ''}'),
        ),
      );

  /// 展示名（quality；缺省为「自适应」）。
  final String label;
  final String url;

  /// `hls` / `dash` / `mp4`。
  final String format;
  final Map<String, String>? headers;

  @override
  String toString() => 'VideoStreamOption($label, $format)';
}

/// 一条字幕轨。
class SubtitleOption {
  const SubtitleOption({required this.label, required this.url, required this.lang});

  factory SubtitleOption.fromSubtitle(Subtitle subtitle) => SubtitleOption(
        label: subtitle.lang,
        url: subtitle.url,
        lang: subtitle.lang,
      );

  final String label;
  final String url;
  final String lang;
}

/// 一集的播放源：画质列表 + 外挂字幕。不带任何站点知识。
class VideoSource {
  const VideoSource({
    required this.title,
    required this.streams,
    this.subtitles = const <SubtitleOption>[],
  });

  factory VideoSource.fromChapter({
    required String title,
    required List<VideoStream> streams,
    List<Subtitle> subtitles = const <Subtitle>[],
  }) =>
      VideoSource(
        title: title,
        streams: streams
            .map(VideoStreamOption.fromStream)
            .toList(growable: false),
        subtitles: subtitles
            .map(SubtitleOption.fromSubtitle)
            .toList(growable: false),
      );

  final String title;
  final List<VideoStreamOption> streams;
  final List<SubtitleOption> subtitles;

  /// 默认画质：第一条（`SPEC.md` 8.3：默认「自适应」或最高可用）。
  String? get defaultQuality => streams.isEmpty ? null : streams.first.label;

  VideoStreamOption? streamFor(String? quality) {
    if (streams.isEmpty) return null;
    if (quality == null) return streams.first;
    for (final VideoStreamOption option in streams) {
      if (option.label == quality) return option;
    }
    return streams.first;
  }
}

/// 播放器快照（不可变；每次变化整份替换，方便 `ValueListenableBuilder`）。
class PlayerSnapshot {
  const PlayerSnapshot({
    this.playing = false,
    this.buffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 1,
    this.brightness = 1,
    this.speed = 1,
    this.quality,
    this.subtitle,
    this.completed = false,
    this.errorText,
  });

  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;

  /// 0–1。
  final double volume;

  /// 0–1，页面手势层用来压暗画面（真实亮度由平台层实现）。
  final double brightness;

  /// 倍速。
  final double speed;
  final String? quality;
  final SubtitleOption? subtitle;

  /// 播完（用于「标记已看」与「下一集」）。
  final bool completed;

  /// 已经转成人话的错误；为空表示正常。
  final String? errorText;

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    final double value = position.inMilliseconds / duration.inMilliseconds;
    return value < 0 ? 0 : (value > 1 ? 1 : value);
  }

  PlayerSnapshot copyWith({
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    double? volume,
    double? brightness,
    double? speed,
    String? quality,
    SubtitleOption? subtitle,
    bool clearSubtitle = false,
    bool? completed,
    String? errorText,
  }) {
    return PlayerSnapshot(
      playing: playing ?? this.playing,
      buffering: buffering ?? this.buffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      volume: volume ?? this.volume,
      brightness: brightness ?? this.brightness,
      speed: speed ?? this.speed,
      quality: quality ?? this.quality,
      subtitle: clearSubtitle ? null : (subtitle ?? this.subtitle),
      completed: completed ?? this.completed,
      errorText: errorText ?? this.errorText,
    );
  }
}

/// 播放器抽象（`SPEC.md` 8.3「接口先行」）。
///
/// 调用方只认这七个动作：play / pause / seek / setSpeed / setQuality /
/// setSubtitle / setVolume；换 media_kit 时实现换掉、页面不动。
abstract interface class PlayerController {
  ValueListenable<PlayerSnapshot> get snapshot;

  /// 载入一集；[startAt] 是断点续播位置（按秒落库）。
  Future<void> load(VideoSource source, {Duration startAt = Duration.zero});

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> setVolume(double volume);
  Future<void> setBrightness(double value);
  Future<void> setQuality(String qualityLabel);
  Future<void> setSubtitle(SubtitleOption? subtitle);
  Future<void> dispose();
}

/// 进度落库接口：`chapterId + 秒`（`SPEC.md` 8.3「进度按秒落库」）。
abstract interface class ProgressSink {
  Future<void> save({required String chapterId, required int seconds});
}

/// 记录型进度仓库（测试与本地预览用）。
class RecordingProgressSink implements ProgressSink {
  RecordingProgressSink();

  final Map<String, int> saved = <String, int>{};
  final List<String> calls = <String>[];

  @override
  Future<void> save({required String chapterId, required int seconds}) async {
    saved[chapterId] = seconds;
    calls.add('$chapterId@$seconds');
  }
}

/// 假播放器：不用平台通道、不用定时器，测试里用 [advance] 推进时间。
class FakePlayerController implements PlayerController {
  FakePlayerController({
    this.initialDuration = const Duration(minutes: 20),
  });

  final Duration initialDuration;

  final ValueNotifier<PlayerSnapshot> _snapshot =
      ValueNotifier<PlayerSnapshot>(const PlayerSnapshot());

  /// 收到的调用序列（断言页面确实调到抽象层）。
  final List<String> calls = <String>[];
  VideoSource? loadedSource;
  Duration loadedStartAt = Duration.zero;

  @override
  ValueListenable<PlayerSnapshot> get snapshot => _snapshot;

  @override
  Future<void> load(VideoSource source, {Duration startAt = Duration.zero}) async {
    calls.add('load:${source.title}');
    loadedSource = source;
    loadedStartAt = startAt;
    _snapshot.value = PlayerSnapshot(
      duration: initialDuration,
      position: startAt,
      quality: source.defaultQuality,
      buffering: false,
    );
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _snapshot.value = _snapshot.value.copyWith(playing: true, buffering: false);
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _snapshot.value = _snapshot.value.copyWith(playing: false);
  }

  @override
  Future<void> seek(Duration position) async {
    final Duration clamped = _clamp(position);
    calls.add('seek:${clamped.inSeconds}');
    _snapshot.value = _snapshot.value.copyWith(
      position: clamped,
      completed: clamped >= _snapshot.value.duration && _snapshot.value.duration > Duration.zero,
    );
  }

  @override
  Future<void> setSpeed(double speed) async {
    calls.add('speed:$speed');
    _snapshot.value = _snapshot.value.copyWith(speed: speed);
  }

  @override
  Future<void> setVolume(double volume) async {
    final double clamped = volume < 0 ? 0 : (volume > 1 ? 1 : volume);
    calls.add('volume:${clamped.toStringAsFixed(2)}');
    _snapshot.value = _snapshot.value.copyWith(volume: clamped);
  }

  @override
  Future<void> setBrightness(double value) async {
    final double clamped = value < 0 ? 0 : (value > 1 ? 1 : value);
    calls.add('brightness:${clamped.toStringAsFixed(2)}');
    _snapshot.value = _snapshot.value.copyWith(brightness: clamped);
  }

  @override
  Future<void> setQuality(String qualityLabel) async {
    calls.add('quality:$qualityLabel');
    _snapshot.value = _snapshot.value.copyWith(quality: qualityLabel);
  }

  @override
  Future<void> setSubtitle(SubtitleOption? subtitle) async {
    calls.add('subtitle:${subtitle?.label ?? 'off'}');
    _snapshot.value = subtitle == null
        ? _snapshot.value.copyWith(clearSubtitle: true)
        : _snapshot.value.copyWith(subtitle: subtitle);
  }

  /// 播放推进（测试用）：只在 `playing` 时前进，到片尾标记已看。
  void advance(Duration delta) {
    final PlayerSnapshot current = _snapshot.value;
    if (!current.playing) return;
    final Duration next = _clamp(current.position + delta);
    final bool done = next >= current.duration && current.duration > Duration.zero;
    _snapshot.value = current.copyWith(
      position: next,
      completed: done,
      playing: !done,
    );
  }

  /// 到片尾（测试用）。
  void complete() => advance(_snapshot.value.duration);

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    _snapshot.dispose();
  }

  Duration _clamp(Duration value) {
    if (value < Duration.zero) return Duration.zero;
    final Duration duration = _snapshot.value.duration;
    if (duration > Duration.zero && value > duration) return duration;
    return value;
  }
}
