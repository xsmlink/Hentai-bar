import 'package:park_protocol/park_protocol.dart';

/// 视频作为一等媒体的「观看记录」：一条「这部作品看到哪一集的哪一秒」。
///
/// 与漫画/小说共用 `progress` 语义（SPEC 8.3「按秒落库、退出后续播」），
/// 但视频有自己的展示需求：集数 + 时间 + 时长，所以单独建模，不塞进 `LibraryEntry`。
class WatchEntry {
  const WatchEntry({
    required this.sourceId,
    required this.work,
    required this.chapterId,
    required this.chapterTitle,
    required this.chapterIndex,
    required this.positionSec,
    required this.updatedAt,
    this.durationSec,
    this.laterOnly = false,
  });

  final String sourceId;
  final Work work;
  final String chapterId;
  final String chapterTitle;
  final int chapterIndex;

  /// 上次播放到的秒数。
  final int positionSec;

  /// 该集总时长（秒），可空。
  final int? durationSec;
  final DateTime updatedAt;

  /// `true` 表示只加入「稍后观看」，还没开始看。
  final bool laterOnly;

  /// 0–1 的观看比例；没有时长时返回 null。
  double? get fraction {
    final int? d = durationSec;
    if (d == null || d <= 0) return null;
    return (positionSec / d).clamp(0.0, 1.0);
  }

  /// 看完了：有时长且进度 ≥ 95%。
  bool get finished => fraction != null && fraction! >= 0.95;

  WatchEntry copyWith({
    String? chapterId,
    String? chapterTitle,
    int? chapterIndex,
    int? positionSec,
    int? durationSec,
    DateTime? updatedAt,
    bool? laterOnly,
  }) =>
      WatchEntry(
        sourceId: sourceId,
        work: work,
        chapterId: chapterId ?? this.chapterId,
        chapterTitle: chapterTitle ?? this.chapterTitle,
        chapterIndex: chapterIndex ?? this.chapterIndex,
        positionSec: positionSec ?? this.positionSec,
        durationSec: durationSec ?? this.durationSec,
        updatedAt: updatedAt ?? this.updatedAt,
        laterOnly: laterOnly ?? this.laterOnly,
      );
}

/// `mm:ss` 或 `h:mm:ss`（视频选集网格与续播标签共用）。
String formatDuration(int seconds) {
  final int s = seconds < 0 ? 0 : seconds;
  final int h = s ~/ 3600;
  final int m = (s % 3600) ~/ 60;
  final int r = s % 60;
  final String mm = m.toString().padLeft(2, '0');
  final String ss = r.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}
