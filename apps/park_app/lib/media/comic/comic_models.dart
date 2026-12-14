import 'package:park_media/park_media.dart' show cachePath;
import 'package:park_protocol/park_protocol.dart' show ComicPage;

/// 一章漫画：标题 + 页列表（页的 url / headers 直接来自协议实体）。
class ComicChapter {
  const ComicChapter({
    required this.id,
    required this.title,
    required this.pages,
    this.index = 1,
  });

  final String id;
  final String title;
  final List<ComicPage> pages;
  final int index;

  int get pageCount => pages.length;

  /// 缓存键：`sourceId/workId/chapterId/page`（`SPEC.md` 8.1 第 6 条）。
  String cacheKeyFor({
    required String sourceId,
    required String workId,
    required int pageIndex,
  }) =>
      cachePath(
        sourceId: sourceId,
        workId: workId,
        chapterId: id,
        page: pageIndex,
      );
}

/// 预加载策略（`SPEC.md` 8.1 第 5 条）：
/// 当前章 ±2 页；相邻章仅在 Wi-Fi 下预取 2 页。
class ComicPreloadPolicy {
  const ComicPreloadPolicy({this.radius = 2, this.neighborPagesOnWifi = 2});

  /// 当前页前后各预加载几页。
  final int radius;

  /// 相邻章预取页数（仅 Wi-Fi 生效）。
  final int neighborPagesOnWifi;

  /// 需要预加载的页序号（落在 `[0, pageCount)` 内，按升序）。
  List<int> window(int currentIndex, int pageCount) {
    if (pageCount <= 0) return const <int>[];
    final int from = currentIndex - radius < 0 ? 0 : currentIndex - radius;
    final int to = currentIndex + radius >= pageCount
        ? pageCount - 1
        : currentIndex + radius;
    return <int>[for (int i = from; i <= to; i++) i];
  }

  /// 相邻章要预取的页数（非 Wi-Fi 返回 0）。
  int neighborPages({required bool wifi}) =>
      wifi ? neighborPagesOnWifi : 0;
}
