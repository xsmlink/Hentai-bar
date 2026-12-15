import 'package:park_protocol/park_protocol.dart';

/// 一次「打开作品」需要的全部只读数据：作品 + 章节列表。
///
/// 来源可以是插件（`RuntimeHost.invoke(detail)`）或本地库；壳只认这个形状，
/// 不认识它从哪来（`SPEC.md` 3.2 数据流）。
class WorkDetail {
  const WorkDetail({required this.sourceId, required this.work, required this.chapters});

  final String sourceId;
  final Work work;
  final List<Chapter> chapters;

  /// 第几章是「继续阅读」的位置：给上次进度，返回对应下标；没有进度给 0。
  int chapterIndexFor(String? chapterId) {
    if (chapterId == null || chapterId.isEmpty) return 0;
    for (int i = 0; i < chapters.length; i++) {
      if (chapters[i].id == chapterId) return i;
    }
    return 0;
  }
}

/// 一章已经取到的媒体内容（三种载荷之一），阅读器只认这个。
class ChapterContent {
  const ChapterContent({required this.chapter, required this.payload});

  final Chapter chapter;
  final ChapterPayload payload;
}

/// 「打开作品 → 取章节内容」的用例口子。
///
/// 实现可以走真实运行时（插件），也可以走 fixture（演示/测试）；
/// 抛出的 [ParkError] 由 UI 转成人话，不把错误码直接显示给用户（`SPEC.md` 11.2）。
abstract interface class ContentSession {
  Future<WorkDetail> loadDetail(String sourceId, String workId);
  Future<ChapterContent> loadChapter(String sourceId, String chapterId);

  /// 取某个源的首屏 / 翻页（发现页货架用）；源不支持时抛 `E_UNSUPPORTED`。
  Future<List<Work>> feed(String sourceId, {String? cursor});

  /// 在某个源里搜索；源不支持时抛 `E_UNSUPPORTED`（页面按「该源不支持」处理）。
  Future<List<Work>> search(String sourceId, String query, {int page = 1});
}
