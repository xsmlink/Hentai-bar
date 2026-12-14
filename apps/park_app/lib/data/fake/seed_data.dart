import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/library_entry.dart';
import '../../domain/models/reading_progress.dart';

/// 本地预览 / 测试用的种子数据。
///
/// 纪律：不出现任何真实站点、域名；标题、作者、源 id 都是虚构的
/// （`SPEC.md` 12.2 第 2 条「壳不认识站点」）。
abstract final class SeedData {
  static const String comicSource = 'src-demo-comic';
  static const String novelSource = 'src-demo-novel';
  static const String videoSource = 'src-demo-video';

  /// 其余时间基准，保证历史顺序稳定可断言。
  static final DateTime now = DateTime(2026, 12, 14, 20, 30);

  static const Work deepSpace = Work(
    id: 'work-deep-space',
    title: '深空拾荒者',
    tags: <String>['科幻', '冒险'],
    mediaKind: MediaKind.comic,
    author: '柯木',
    summary: '一艘回收船在废弃轨道站之间打捞，直到捞上来一段不属于任何人的录音。',
    latest: '第 40 话 归航',
  );

  static const Work mistHarbor = Work(
    id: 'work-mist-harbor',
    title: '雾港夜行',
    tags: <String>['悬疑', '群像'],
    mediaKind: MediaKind.novel,
    author: '南禾',
    summary: '港口的雾每晚准时出现，而失踪的人只在雾里留下半行字。',
    latest: '第 12 章 潮汐线',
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

  static const Work paperTown = Work(
    id: 'work-paper-town',
    title: '纸片小镇',
    tags: <String>['日常', '治愈'],
    mediaKind: MediaKind.comic,
    author: '阿铢',
    summary: '小镇上的房子是用旧报纸糊的，下雨天要一起修补屋顶。',
    latest: '第 18 话 雨天',
  );

  /// 书架种子：2 条收藏 + 3 条最近阅读（含 1 条重叠）。
  static List<LibraryEntry> library() => <LibraryEntry>[
        LibraryEntry(
          sourceId: comicSource,
          work: deepSpace,
          favorite: true,
          lastReadAt: now.subtract(const Duration(hours: 2)),
          progressLabel: '第 12 话 / 共 40 话',
        ),
        LibraryEntry(
          sourceId: novelSource,
          work: mistHarbor,
          favorite: true,
          lastReadAt: now.subtract(const Duration(hours: 20)),
          progressLabel: '第 3 章 / 共 12 章',
        ),
        LibraryEntry(
          sourceId: videoSource,
          work: mountainSea,
          lastReadAt: now.subtract(const Duration(days: 1, hours: 3)),
          progressLabel: '第 2 集 · 已看 41%',
        ),
        LibraryEntry(
          sourceId: comicSource,
          work: paperTown,
          lastReadAt: now.subtract(const Duration(days: 4)),
          progressLabel: '第 7 话 / 共 18 话',
        ),
      ];

  /// 历史种子：时间倒序（已是倒序，仓库再排序一次兜底）。
  static List<ReadingProgress> history() => <ReadingProgress>[
        ReadingProgress(
          sourceId: comicSource,
          work: deepSpace,
          chapterTitle: '第 12 话 静默区',
          chapterIndex: 12,
          fraction: 0.62,
          updatedAt: now.subtract(const Duration(hours: 2)),
        ),
        ReadingProgress(
          sourceId: videoSource,
          work: mountainSea,
          chapterTitle: '第 2 集 雾线',
          chapterIndex: 2,
          fraction: 0.41,
          updatedAt: now.subtract(const Duration(days: 1, hours: 3)),
        ),
        ReadingProgress(
          sourceId: comicSource,
          work: paperTown,
          chapterTitle: '第 7 话 屋顶',
          chapterIndex: 7,
          fraction: 1,
          updatedAt: now.subtract(const Duration(days: 4)),
        ),
      ];
}
