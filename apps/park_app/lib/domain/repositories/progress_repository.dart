import '../models/reading_progress.dart';

/// 阅读进度 / 历史仓库。
abstract interface class ProgressRepository {
  /// 全部历史，按时间倒序。
  Future<List<ReadingProgress>> history();

  /// 清空历史（二次确认在 UI 侧做，仓库只执行）。
  Future<void> clearHistory();

  /// 记录 / 更新一条进度。
  Future<void> record(ReadingProgress progress);
}
