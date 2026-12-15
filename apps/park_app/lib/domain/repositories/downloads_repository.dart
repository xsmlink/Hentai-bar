import '../models/download_task.dart';
import '../models/library_entry.dart';

/// 下载仓库：任务队列与三段状态（进行中 / 已完成 / 失败）。
abstract interface class DownloadsRepository {
  /// 全部任务（顺序即创建顺序）。
  Future<List<DownloadTask>> load();

  /// 发起一章节下载。
  Future<DownloadTask> enqueue(
    LibraryEntry entry, {
    required String chapterLabel,
    int totalUnits = 20,
    String? chapterId,
  });

  Future<void> pause(String taskId);
  Future<void> resume(String taskId);

  /// 失败任务重试（回到排队态，进度不清零）。
  Future<void> retry(String taskId);

  /// 清理已完成（只删文件记录，不动收藏）。
  Future<void> clearCompleted();

  /// 清理失败任务。
  Future<void> clearFailed();
}
