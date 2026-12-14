import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/discovery_feed.dart';
import '../../domain/models/search_result.dart';
import '../../domain/models/source_entry.dart';
import '../../domain/repositories/discovery_repository.dart';
import 'fake_repositories.dart' show kFakeLatency;
import 'demo_content_session.dart';
import 'seed_data.dart';

Future<void> _wait(Duration latency) => latency == Duration.zero
    ? Future<void>.value()
    : Future<void>.delayed(latency);

/// 发现页的本地种子数据：三个分类频道 × 每类 8 条，继续看 4 条，榜单 12 条。
///
/// 纪律：标题 / 作者 / 源名全部虚构，不出现任何真实站点或域名
/// （`SPEC.md` 12.2 第 2 条「壳不认识站点」）。
abstract final class DiscoverySeed {
  static const String comicSourceId = SeedData.comicSource;
  static const String novelSourceId = SeedData.novelSource;
  static const String videoSourceId = SeedData.videoSource;

  static const String comicSourceName = '漫游漫画';
  static const String novelSourceName = '雾港文库';
  static const String videoSourceName = '取景台';

  static const List<String> comicTitles = <String>[
    '深空拾荒者',
    '纸片小镇',
    '潮汐纹样',
    '铁皮信使',
    '逐光记',
    '旧码头',
    '北岸回声',
    '雾中来信',
  ];

  static const List<String> novelTitles = <String>[
    '雾港夜行',
    '无声电台',
    '雪线以南',
    '借来的名字',
    '冬泳者',
    '灯塔值班表',
    '空房间的来信',
    '慢速列车',
  ];

  static const List<String> videoTitles = <String>[
    '山与海之间',
    '夜行观测站',
    '一条河的四季',
    '手工测绘',
    '礁石上的钟',
    '风从峡谷来',
    '旧城拾遗',
    '候鸟与灯',
  ];

  static const List<String> _authors = <String>[
    '柯木',
    '南禾',
    '阿铢',
    '琳川',
    '苏野',
    '白陶',
    '迟野',
    '木子',
  ];

  static DiscoveryItem _item({
    required String sourceId,
    required String sourceName,
    required MediaKind kind,
    required String title,
    required int index,
    String? latestText,
    int? heat,
    int? rank,
    String? progressLabel,
    double progress = 0,
    int hoursAgo = 0,
  }) {
    return DiscoveryItem(
      sourceId: sourceId,
      sourceName: sourceName,
      work: Work(
        id: '${kind.wire}-$index',
        title: title,
        tags: <String>[kind.wire, index.isEven ? '连载' : '完结'],
        mediaKind: kind,
        author: _authors[index % _authors.length],
        latest: latestText,
        summary: '《$title》的简介占位：这一条来自本地种子数据。',
      ),
      latestText: latestText,
      heat: heat,
      rank: rank,
      progressLabel: progressLabel,
      progress: progress,
      updatedAt: SeedData.now.subtract(Duration(hours: hoursAgo)),
    );
  }

  static List<DiscoveryItem> _latestOf({
    required String sourceId,
    required String sourceName,
    required MediaKind kind,
    required List<String> titles,
  }) {
    return <DiscoveryItem>[
      for (int i = 0; i < titles.length; i++)
        _item(
          sourceId: sourceId,
          sourceName: sourceName,
          kind: kind,
          title: titles[i],
          index: i + 1,
          latestText: kind == MediaKind.video
              ? '第 ${i + 1} 集'
              : (kind == MediaKind.novel
                  ? '第 ${i + 3} 章 新章'
                  : '第 ${i + 10} 话 新话'),
          hoursAgo: i * 3 + 1,
        ),
    ];
  }

  /// 最新更新：三类各 8 条，共 24 条。
  static List<DiscoveryItem> latest() => <DiscoveryItem>[
        ..._latestOf(
          sourceId: comicSourceId,
          sourceName: comicSourceName,
          kind: MediaKind.comic,
          titles: comicTitles,
        ),
        ..._latestOf(
          sourceId: novelSourceId,
          sourceName: novelSourceName,
          kind: MediaKind.novel,
          titles: novelTitles,
        ),
        ..._latestOf(
          sourceId: videoSourceId,
          sourceName: videoSourceName,
          kind: MediaKind.video,
          titles: videoTitles,
        ),
      ];

  /// 继续看：4 条，覆盖 comic / novel / video。
  static List<DiscoveryItem> continueReading() => <DiscoveryItem>[
        _item(
          sourceId: comicSourceId,
          sourceName: comicSourceName,
          kind: MediaKind.comic,
          title: comicTitles[0],
          index: 1,
          latestText: '第 12 话 静默区',
          progressLabel: '第 12 话 / 共 40 话',
          progress: 0.3,
          hoursAgo: 2,
        ),
        _item(
          sourceId: novelSourceId,
          sourceName: novelSourceName,
          kind: MediaKind.novel,
          title: novelTitles[0],
          index: 1,
          latestText: '第 3 章 潮汐线',
          progressLabel: '第 3 章 / 共 12 章',
          progress: 0.25,
          hoursAgo: 6,
        ),
        _item(
          sourceId: videoSourceId,
          sourceName: videoSourceName,
          kind: MediaKind.video,
          title: videoTitles[0],
          index: 1,
          latestText: '第 2 集 雾线',
          progressLabel: '第 2 集 · 已看 41%',
          progress: 0.41,
          hoursAgo: 27,
        ),
        _item(
          sourceId: comicSourceId,
          sourceName: comicSourceName,
          kind: MediaKind.comic,
          title: comicTitles[1],
          index: 2,
          latestText: '第 7 话 屋顶',
          progressLabel: '第 7 话 / 共 18 话',
          progress: 0.39,
          hoursAgo: 96,
        ),
      ];

  /// 榜单：12 条，跨三种媒体。
  static List<DiscoveryItem> ranking() {
    final List<DiscoveryItem> pool = <DiscoveryItem>[
      ..._latestOf(
        sourceId: comicSourceId,
        sourceName: comicSourceName,
        kind: MediaKind.comic,
        titles: comicTitles,
      ),
      ..._latestOf(
        sourceId: novelSourceId,
        sourceName: novelSourceName,
        kind: MediaKind.novel,
        titles: novelTitles,
      ),
      ..._latestOf(
        sourceId: videoSourceId,
        sourceName: videoSourceName,
        kind: MediaKind.video,
        titles: videoTitles,
      ),
    ];
    return <DiscoveryItem>[
      for (int i = 0; i < 12; i++)
        pool[i].copyWith(rank: i + 1, heat: 42000 - i * 3100),
    ];
  }

  /// 把种子里的每部作品都登记进演示内容库，并把它的源绑定成种子里的源。
  /// 这样「发现 → 详情 → 阅读」对种子里的**每一条**都成立，而不只是内置四部。
  static void _registerWithSession(List<DiscoveryItem> items) {
    for (final DiscoveryItem item in items) {
      DemoContentSession.register(item.work);
      DemoContentSession.bindSource(item.work.id, item.sourceId);
    }
  }

  static DiscoveryFeed feed() {
    final List<DiscoveryItem> all = <DiscoveryItem>[
      ...latest(),
      ...continueReading(),
      ...ranking(),
    ];
    _registerWithSession(all);
    return DiscoveryFeed(
        continueReading: continueReading(),
        latest: latest(),
        ranking: ranking(),
        updatedAt: SeedData.now,
      );
  }

  /// 搜索语料：把最新更新的 24 条当成本地可搜的作品。
  static List<SearchHit> searchCorpus() => <SearchHit>[
        for (final DiscoveryItem item in latest())
          SearchHit(
            sourceId: item.sourceId,
            sourceName: item.sourceName,
            work: item.work,
            latestText: item.latestText,
            updatedAt: item.updatedAt,
          ),
      ];

  /// 三个源的域侧记录（搜索筛选用）。
  static List<SourceEntry> sourceEntries() => const <SourceEntry>[
        SourceEntry(
          id: comicSourceId,
          name: comicSourceName,
          version: '1.0.0',
          apiVersion: 1,
          mediaKinds: <MediaKind>[MediaKind.comic],
        ),
        SourceEntry(
          id: novelSourceId,
          name: novelSourceName,
          version: '1.0.0',
          apiVersion: 1,
          mediaKinds: <MediaKind>[MediaKind.novel],
        ),
        SourceEntry(
          id: videoSourceId,
          name: videoSourceName,
          version: '1.0.0',
          apiVersion: 1,
          mediaKinds: <MediaKind>[MediaKind.video],
        ),
      ];
}

/// 内存发现页仓库：延迟可注入、失败可注入，`loadCount` 供「切换分类不重新加载」断言。
class FakeDiscoveryRepository implements DiscoveryRepository {
  FakeDiscoveryRepository({
    DiscoveryFeed? feed,
    this.latency = kFakeLatency,
    this.failure,
  }) : _feed = feed ?? DiscoverySeed.feed();

  final DiscoveryFeed _feed;
  final Duration latency;

  /// 非空时每次 `feed()` 都抛这个错误。
  final Object? failure;

  /// 被调用次数（下拉刷新 / 重试会 +1，切分类不会）。
  int loadCount = 0;

  @override
  Future<DiscoveryFeed> feed() async {
    await _wait(latency);
    loadCount += 1;
    final Object? error = failure;
    if (error != null) throw error;
    return _feed;
  }
}
