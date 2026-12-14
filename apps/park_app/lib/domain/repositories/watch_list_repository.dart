import '../models/watch_list.dart';

/// 观看列表仓库：稍后观看 + 观看历史 + 续播位置（视频一等媒体，参考 Han1meViewer 的本地列表）。
///
/// 与书架的 `LibraryRepository` 平级，互不依赖：收藏一本书和「稍后观看」一部剧是两件事。
abstract interface class WatchListRepository {
  /// 稍后观看，按加入时间倒序。
  Future<List<WatchEntry>> later();

  /// 观看历史，按最近更新时间倒序。
  Future<List<WatchEntry>> history();

  /// 加入稍后观看（已在则不重复）。
  Future<void> addToLater(WatchEntry entry);

  /// 记录/更新播放进度（同时写入历史）。
  Future<void> recordProgress({
    required String sourceId,
    required String workId,
    required String chapterId,
    required String chapterTitle,
    required int chapterIndex,
    required int positionSec,
    int? durationSec,
  });

  /// 某部作品的续播位置；没看过返回 null。
  Future<WatchEntry?> resumeOf(String sourceId, String workId);

  /// 是否在稍后观看里。
  Future<bool> isLater(String sourceId, String workId);

  /// 从稍后观看移除（历史不受影响）。
  Future<void> removeLater(String sourceId, String workId);

  /// 清空观看历史（稍后观看保留）。
  Future<void> clearHistory();
}
