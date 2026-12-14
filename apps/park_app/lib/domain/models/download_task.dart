import 'package:park_protocol/park_protocol.dart';

import 'failure_copy.dart';

/// 下载任务所处的段（`SPEC.md` 第 10 章第 8 行：进行中 / 已完成 / 失败三段）。
enum DownloadStage {
  /// 排队或传输中，以及被用户暂停（暂停仍归「进行中」，只是不能自动跑）。
  running,
  paused,
  completed,
  failed;

  bool get isActive => this == running || this == paused;
}

/// 一次下载任务。进度以「章节 / 页数」为单位的整数计数，避免浮点累加漂移。
class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.sourceId,
    required this.work,
    required this.chapterLabel,
    required this.done,
    required this.total,
    required this.stage,
    this.createdAt,
    this.failureHint,
  });

  final String id;
  final String sourceId;
  final Work work;

  /// 例如「第 3 话」「第 12 章」。
  final String chapterLabel;
  final int done;
  final int total;
  final DownloadStage stage;
  final DateTime? createdAt;

  /// 失败时给用户看的一句话（人话，不是错误码）。
  final String? failureHint;

  /// 0–1。总数为 0 时视为未开始。
  double get progress {
    if (total <= 0) return 0;
    final double value = done / total;
    return value < 0 ? 0 : (value > 1 ? 1 : value);
  }

  int get percent => (progress * 100).round();

  DownloadTask copyWith({
    String? sourceId,
    Work? work,
    String? chapterLabel,
    int? done,
    int? total,
    DownloadStage? stage,
    DateTime? createdAt,
    String? failureHint,
    bool clearFailure = false,
  }) {
    return DownloadTask(
      id: id,
      sourceId: sourceId ?? this.sourceId,
      work: work ?? this.work,
      chapterLabel: chapterLabel ?? this.chapterLabel,
      done: done ?? this.done,
      total: total ?? this.total,
      stage: stage ?? this.stage,
      createdAt: createdAt ?? this.createdAt,
      failureHint:
          clearFailure ? null : (failureHint ?? this.failureHint),
    );
  }

  /// 失败时的默认提示，保证 UI 永远有话可说。
  String get hintOrGeneric => failureHint ?? FailureCopy.downloadFailed;

  @override
  String toString() => 'DownloadTask($id, ${stage.name}, $done/$total)';
}
