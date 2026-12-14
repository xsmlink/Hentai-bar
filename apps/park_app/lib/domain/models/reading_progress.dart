import 'package:park_protocol/park_protocol.dart';

/// 一条阅读历史（进度）。按 [updatedAt] 倒序展示。
class ReadingProgress {
  const ReadingProgress({
    required this.sourceId,
    required this.work,
    required this.chapterTitle,
    required this.chapterIndex,
    required this.updatedAt,
    this.fraction = 0,
  });

  final String sourceId;
  final Work work;
  final String chapterTitle;
  final int chapterIndex;

  /// 本章内进度 0–1。
  final double fraction;
  final DateTime updatedAt;

  ReadingProgress copyWith({
    String? sourceId,
    Work? work,
    String? chapterTitle,
    int? chapterIndex,
    double? fraction,
    DateTime? updatedAt,
  }) {
    return ReadingProgress(
      sourceId: sourceId ?? this.sourceId,
      work: work ?? this.work,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      fraction: fraction ?? this.fraction,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// 进度百分比（0–100 的整数），用于「已读 37%」。
  int get percent {
    final double clamped = fraction < 0 ? 0 : (fraction > 1 ? 1 : fraction);
    return (clamped * 100).round();
  }

  @override
  String toString() =>
      'ReadingProgress(${work.id}, $chapterTitle, ${updatedAt.toIso8601String()})';
}
