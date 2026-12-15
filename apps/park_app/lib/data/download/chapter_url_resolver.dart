import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/content_session.dart';

/// 下载队列只认「单元 = 一页」，这里把队列的 `chapterKey` 还原成真实页地址。
///
/// 约定：`chapterKey = "<sourceId>|<workId>|<chapterId>"`（见 DriftDownloadsRepository）。
/// 漫画返回每页 URL；小说/视频没有「页」，返回空列表（队列会直接判失败并给人话）。
class ChapterUrlResolver {
  ChapterUrlResolver(this.session);

  final ContentSession session;
  final Map<String, List<String>> _cache = <String, List<String>>{};

  Future<List<String>> resolve(String chapterKey) async {
    final List<String>? cached = _cache[chapterKey];
    if (cached != null) return cached;

    final List<String> parts = chapterKey.split('|');
    if (parts.length < 3) return const <String>[];
    final String sourceId = parts[0];
    final String chapterId = parts.sublist(2).join('|');
    final ChapterContent content = await session.loadChapter(sourceId, chapterId);
    final ChapterPayload payload = content.payload;
    final List<String> urls = switch (payload) {
      ComicPayload(:final List<ComicPage> pages) => <String>[
          for (final ComicPage page in pages) page.url,
        ],
      _ => const <String>[],
    };
    _cache[chapterKey] = urls;
    return urls;
  }
}
