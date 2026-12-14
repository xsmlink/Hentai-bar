import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/catalog_source.dart';
import '../../domain/models/content_session.dart';
import '../../domain/models/search_result.dart';
import '../../domain/models/source_entry.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../domain/repositories/search_repository.dart';

/// 真实聚合搜索：对**已安装的源**逐个调 `ContentSession.search`，按源分组返回。
///
/// - 单源失败只让该源变成失败态（页面显示「此源失败 · 重试」），不影响其它源；
/// - 游标就是页码（源的 `search({page})` 本身分页），壳不解析源内部游标；
/// - 没有装任何源时返回空结果，页面走空态「去装源」。
class CatalogSearchRepository implements SearchRepository {
  CatalogSearchRepository({
    required this.catalog,
    required this.session,
  });

  final CatalogRepository catalog;
  final ContentSession session;

  /// 只搜已安装且启用的源；源名用于分组标题。
  Future<List<SourceEntry>> _searchable() async {
    final List<CatalogSource> all = await catalog.all();
    return <SourceEntry>[
      for (final CatalogSource s in all)
        if (s.installed)
          SourceEntry(
            id: s.key,
            name: s.name,
            version: s.version,
            apiVersion: 1,
            mediaKinds: s.mediaKinds,
          ),
    ];
  }

  @override
  Future<List<SourceEntry>> sources() => _searchable();

  @override
  Future<SearchResponse> search({
    required String query,
    SearchFilters filters = const SearchFilters(),
    String? cursor,
    int pageSize = 10,
  }) async {
    final int page = int.tryParse(cursor ?? '') ?? 1;
    final List<SourceEntry> entries = await _searchable();
    if (entries.isEmpty) return SearchResponse.empty(query: query);

    final List<SourceSearchResult> groups = <SourceSearchResult>[];
    for (final SourceEntry entry in entries) {
      if (filters.sourceId != null && filters.sourceId != entry.id) continue;
      try {
        final List<Work> works = await session.search(entry.id, query, page: page);
        final List<SearchHit> hits = <SearchHit>[
          for (final Work w in works)
            if (filters.mediaKind == null || w.mediaKind == filters.mediaKind)
              SearchHit(sourceId: entry.id, sourceName: entry.name, work: w),
        ];
        groups.add(SourceSearchResult(
          sourceId: entry.id,
          sourceName: entry.name,
          status: SourceSearchStatus.done,
          hits: hits,
        ));
      } catch (_) {
        groups.add(SourceSearchResult.failed(
          sourceId: entry.id,
          sourceName: entry.name,
          hint: '这个源暂时搜不了',
        ));
      }
    }
    return SearchResponse(
      query: query,
      groups: groups,
      nextCursor: groups.any((SourceSearchResult g) => g.hits.isNotEmpty)
          ? '${page + 1}'
          : null,
    );
  }

  @override
  Future<SourceSearchResult> retrySource({
    required String sourceId,
    required String query,
    SearchFilters filters = const SearchFilters(),
  }) async {
    final List<SourceEntry> entries = await _searchable();
    final SourceEntry? entry =
        entries.where((SourceEntry e) => e.id == sourceId).firstOrNull;
    if (entry == null) {
      return SourceSearchResult.failed(
        sourceId: sourceId,
        sourceName: sourceId,
        hint: '这个源没安装',
      );
    }
    try {
      final List<Work> works = await session.search(sourceId, query);
      return SourceSearchResult(
        sourceId: entry.id,
        sourceName: entry.name,
        status: SourceSearchStatus.done,
        hits: <SearchHit>[
          for (final Work w in works)
            SearchHit(sourceId: entry.id, sourceName: entry.name, work: w),
        ],
      );
    } catch (_) {
      return SourceSearchResult.failed(
        sourceId: entry.id,
        sourceName: entry.name,
        hint: '这个源暂时搜不了',
      );
    }
  }
}
