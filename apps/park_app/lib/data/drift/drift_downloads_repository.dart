/// 下载仓库的 drift 实现：把 Domain 的六个动作接到 [DownloadQueue]。
library;

import 'dart:async';
import 'dart:io';

import 'package:park_data/park_data.dart';

import '../../domain/models/download_task.dart';
import '../../domain/models/library_entry.dart';
import '../../domain/repositories/download_cancel.dart';
import '../../domain/repositories/downloads_repository.dart';
import '../download/download_queue.dart';
import '../download/download_transport.dart';

class DriftDownloadsRepository
    implements DownloadsRepository, CancellableDownloads {
  DriftDownloadsRepository(
    ParkDatabase db, {
    required DownloadTransport transport,
    required Directory outputDir,
    int Function()? clock,
  }) : queue = DownloadQueue(
          db: db,
          transport: transport,
          outputDir: outputDir,
          clock: clock,
        );

  /// 队列本体（测试要显式 `await repo.queue.pump()` 断言状态机，故对外暴露）。
  final DownloadQueue queue;

  @override
  Future<List<DownloadTask>> load() async {
    // 上次进程被掐断留下的 running 先清回 queued，再把当前状态交给 UI。
    await queue.recover();
    final List<DownloadTask> tasks = await queue.tasks();
    if (tasks.any((DownloadTask t) => t.stage == DownloadStage.running)) {
      // 还有活干：后台接着跑，不阻塞首帧。
      unawaited(queue.pump());
    }
    return tasks;
  }

  @override
  Future<DownloadTask> enqueue(
    LibraryEntry entry, {
    required String chapterLabel,
    int totalUnits = 20,
    String? chapterId,
  }) {
    return queue.enqueue(
      sourceId: entry.sourceId,
      work: entry.work,
      chapterLabel: chapterLabel,
      // 章节键：源 | 作品 | 章节（下载传输用它反查每页 URL）
      chapterKey: chapterId == null
          ? '${entry.sourceId}|${entry.work.id}|$chapterLabel'
          : '${entry.sourceId}|${entry.work.id}|$chapterId',
      totalUnits: totalUnits,
    );
  }

  @override
  Future<void> pause(String taskId) => queue.pause(taskId);

  @override
  Future<void> resume(String taskId) => queue.resume(taskId);

  @override
  Future<void> retry(String taskId) => queue.retry(taskId);

  @override
  Future<void> clearCompleted() => queue.clearCompleted();

  @override
  Future<void> clearFailed() => queue.clearFailed();

  @override
  Future<void> cancel(String taskId) => queue.cancel(taskId);
}
