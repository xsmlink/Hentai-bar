import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/catalog_source.dart';
import '../../domain/models/content_session.dart';
import '../../domain/models/discovery_feed.dart';
import '../../domain/models/library_entry.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../domain/repositories/discovery_repository.dart';
import '../../domain/repositories/library_repository.dart';

/// 真实发现页：把**已安装源**的 feed 聚合成 HentaiPark 式站点货架。
///
/// - 没有安装任何源 → 空 feed（页面走「去装源」空态），不再有任何演示作品；
/// - 单个源失败只跳过该源（错误记录在源诊断里），不影响其它源；
/// - 「继续看」来自书架最近阅读（有进度的条目）。
class CatalogDiscoveryRepository implements DiscoveryRepository {
  CatalogDiscoveryRepository({
    required this.catalog,
    required this.session,
    required this.library,
    this.maxItemsPerSource = 12,
  });

  final CatalogRepository catalog;
  final ContentSession session;
  final LibraryRepository library;
  final int maxItemsPerSource;

  @override
  Future<DiscoveryFeed> feed() async {
    final List<CatalogSource> installed = <CatalogSource>[
      for (final CatalogSource s in await catalog.all())
        if (s.installed) s,
    ];
    if (installed.isEmpty) return const DiscoveryFeed.empty();

    final List<DiscoveryItem> latest = <DiscoveryItem>[];
    for (final CatalogSource source in installed) {
      try {
        final List<Work> works = await session.feed(source.key);
        var taken = 0;
        for (final Work work in works) {
          if (taken >= maxItemsPerSource) break;
          taken += 1;
          latest.add(DiscoveryItem(
            sourceId: source.key,
            sourceName: source.name,
            work: work,
            latestText: work.latest,
          ));
        }
      } catch (_) {
        // 单源失败跳过；诊断页能看到原因
      }
    }

    return DiscoveryFeed(
      continueReading: await _continueReading(),
      latest: latest,
      ranking: const <DiscoveryItem>[],
      updatedAt: DateTime.now(),
    );
  }

  Future<List<DiscoveryItem>> _continueReading() async {
    final List<LibraryEntry> recent = await library.recent(limit: 8);
    return <DiscoveryItem>[
      for (final LibraryEntry entry in recent)
        if (entry.progressLabel != null)
          DiscoveryItem(
            sourceId: entry.sourceId,
            sourceName: entry.sourceId,
            work: entry.work,
            latestText: entry.progressLabel,
            progressLabel: entry.progressLabel,
            updatedAt: entry.lastReadAt,
          ),
    ];
  }
}
