import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/content_session.dart';

/// 演示 / 测试用 [ContentSession]：数据全部内置，不联网、不依赖插件。
///
/// 三个源各两部作品，章节 id 形如 `<work>-c<n>`；漫画页 URL 指向
/// 「合成图」协议（由 `SyntheticImageDecoder` 解释，不产生任何网络请求）。
class DemoContentSession implements ContentSession {
  DemoContentSession();

  static const String comicSource = 'src-demo-comic';
  static const String novelSource = 'src-demo-novel';
  static const String videoSource = 'src-demo-video';

  static const Work deepSpace = Work(
    id: 'work-deep-space',
    title: '深空拾荒者',
    tags: <String>['科幻', '冒险'],
    mediaKind: MediaKind.comic,
    author: '柯木',
    summary: '一艘回收船在废弃轨道站之间打捞，直到捞上来一段不属于任何人的录音。',
    latest: '第 3 话 归航',
  );

  static const Work paperTown = Work(
    id: 'work-paper-town',
    title: '纸片小镇',
    tags: <String>['日常', '治愈'],
    mediaKind: MediaKind.comic,
    author: '阿铢',
    summary: '小镇上的房子是用旧报纸糊的，下雨天要一起修补屋顶。',
    latest: '第 3 话 雨天',
  );

  static const Work mistHarbor = Work(
    id: 'work-mist-harbor',
    title: '雾港夜行',
    tags: <String>['悬疑', '群像'],
    mediaKind: MediaKind.novel,
    author: '南禾',
    summary: '港口的雾每晚准时出现，而失踪的人只在雾里留下半行字。',
    latest: '第 3 章 潮汐线',
  );

  static const Work mountainSea = Work(
    id: 'work-mountain-sea',
    title: '山与海之间',
    tags: <String>['纪录', '自然'],
    mediaKind: MediaKind.video,
    author: '取景组',
    summary: '一条从雪线走到礁石的路线，记录沿途的季节与人。',
    latest: '第 3 集 礁石',
  );

  static const Map<MediaKind, String> _sourceByKind = <MediaKind, String>{
    MediaKind.comic: comicSource,
    MediaKind.novel: novelSource,
    MediaKind.video: videoSource,
  };

  /// 作品所属源：登记时没指定就按媒体类型推断。
  static String sourceOf(Work work) => _sourceOverride[work.id] ?? _sourceByKind[work.mediaKind]!;
  static final Map<String, String> _sourceOverride = <String, String>{};

  /// 指定某部作品的源（发现/搜索条目自带 sourceId 时用它，保证路由一致）。
  static void bindSource(String workId, String sourceId) =>
      _sourceOverride[workId] = sourceId;

  static final Map<String, Work> _registry = <String, Work>{
    for (final Work w in <Work>[deepSpace, paperTown, mistHarbor, mountainSea]) w.id: w,
  };

  /// 登记一部作品（发现 / 搜索种子里的条目用同一份 id 登记，点开就能读）。
  /// 同 id 重复登记以先登记者为准，保证会话稳定。
  static void register(Work work) => _registry.putIfAbsent(work.id, () => work);

  /// 登记一批。
  static void registerAll(Iterable<Work> works) {
    for (final Work w in works) {
      register(w);
    }
  }

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    for (final Work work in _registry.values) {
      if (work.id == workId && sourceOf(work) == sourceId) {
        return WorkDetail(sourceId: sourceId, work: work, chapters: _chaptersOf(work));
      }
    }
    throw ParkError(ErrorCode.notfound, '这部作品不在演示库里', sourceKey: sourceId, method: 'detail');
  }

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    for (final Work work in _registry.values) {
      if (sourceOf(work) != sourceId) continue;
      final List<Chapter> chapters = _chaptersOf(work);
      for (final Chapter chapter in chapters) {
        if (chapter.id != chapterId) continue;
        return ChapterContent(chapter: chapter, payload: _payloadFor(work, chapter));
      }
    }
    throw ParkError(ErrorCode.notfound, '这一章不在演示库里', sourceKey: sourceId, method: 'chapter');
  }

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
    return <Work>[
      for (final Work w in _registry.values)
        if (sourceOf(w) == sourceId) w,
    ];
  }

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final String q = query.trim().toLowerCase();
    return <Work>[
      for (final Work w in _registry.values)
        if (sourceOf(w) == sourceId &&
            (q.isEmpty ||
                w.title.toLowerCase().contains(q) ||
                w.tags.any((String t) => t.toLowerCase().contains(q))))
          w,
    ];
  }

  static List<Chapter> _chaptersOf(Work work) => <Chapter>[
        for (int i = 1; i <= 3; i++)
          Chapter(
            id: '${work.id}-c$i',
            title: '${work.mediaKind == MediaKind.novel ? '第 $i 章' : work.mediaKind == MediaKind.video ? '第 $i 集' : '第 $i 话'} · ${_subtitle(i)}',
            index: i,
            // 漫画：页数；视频：时长（秒）；小说：无
            count: switch (work.mediaKind) {
              MediaKind.comic => 6,
              MediaKind.video => 1440,
              MediaKind.novel => null,
            },
          ),
      ];

  static String _subtitle(int i) => const <String>['潮汐', '归航', '礁石'][i - 1];

  static ChapterPayload _payloadFor(Work work, Chapter chapter) {
    final int pages = 4 + chapter.index;
    switch (work.mediaKind) {
      case MediaKind.comic:
        return ComicPayload(
          pages: <ComicPage>[
            for (int i = 1; i <= pages; i++)
              ComicPage(
                url: 'synthetic://page/${work.id}/${chapter.index}/$i',
                width: 800,
                height: 1200,
              ),
          ],
        );
      case MediaKind.novel:
        return NovelPayload(
          format: 'text',
          title: chapter.title,
          content: _novelText(chapter.index),
        );
      case MediaKind.video:
        return const VideoPayload(
          streams: <VideoStream>[
            VideoStream(url: 'synthetic://video/master.m3u8', type: 'hls', quality: '1080p'),
            VideoStream(url: 'synthetic://video/720.m3u8', type: 'hls', quality: '720p'),
          ],
          durationSec: 1440,
        );
    }
  }

  static String _novelText(int chapter) {
    final StringBuffer sb = StringBuffer('${chapter == 1 ? '潮汐线' : chapter == 2 ? '归航' : '礁石'}\n\n');
    for (int i = 1; i <= 28; i++) {
      sb.write('雾从海面漫上码头的时候，第 $i 盏路灯正好熄灭。');
      sb.write('港口的人早已习惯这种顺序：先听见汽笛，再看见船，最后才看见人。');
      sb.write('而今晚的船迟迟没有靠岸。\n\n');
    }
    return sb.toString();
  }
}
