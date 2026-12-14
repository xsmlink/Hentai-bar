import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/search_result.dart';
import '../../domain/models/source_entry.dart';
import '../../domain/repositories/search_repository.dart';
import 'fake_discovery_repository.dart' show DiscoverySeed;
import 'fake_repositories.dart' show kFakeLatency;

Future<void> _wait(Duration latency) => latency == Duration.zero
    ? Future<void>.value()
    : Future<void>.delayed(latency);

/// 内存聚合搜索仓库：延迟 / 失败 / 单源失败 / 仍在搜索都能注入。
///
/// - `query` 为空 → 返回全部（发现式浏览）；
/// - 支持按 `mediaKind` / `sourceId` 过滤与三种排序；
/// - 分页用不透明游标（这里就是偏移量字符串）；
/// - `failingSources` 里的源返回失败组，页面只让那一组显示「此源失败 · 重试」。
class FakeSearchRepository implements SearchRepository {
  FakeSearchRepository({
    List<SearchHit>? corpus,
    List<SourceEntry>? sources,
    this.latency = kFakeLatency,
    this.failure,
    Set<String> failingSources = const <String>{},
    this.pendingSources = 0,
    this.defaultPageSize = 10,
  })  : _corpus = List<SearchHit>.of(corpus ?? DiscoverySeed.searchCorpus()),
        _sources = List<SourceEntry>.of(sources ?? DiscoverySeed.sourceEntries()),
        _failing = Set<String>.of(failingSources);

  final List<SearchHit> _corpus;
  final List<SourceEntry> _sources;
  final Set<String> _failing;

  Duration latency;

  /// 非空时每次都抛这个错误（整页失败态）。
  Object? failure;

  /// 模拟「N 个源仍在搜索」。
  int pendingSources;
  final int defaultPageSize;

  /// 搜索次数（分页/重试/切筛选都会 +1）。
  int searchCount = 0;

  /// 最近一次搜索用的关键词 / 筛选 / 游标（测试断言用）。
  String? lastQuery;
  SearchFilters? lastFilters;
  String? lastCursor;

  /// 当前仍标记失败的源。
  Set<String> get failingSources => Set<String>.unmodifiable(_failing);

  @override
  Future<List<SourceEntry>> sources() async {
    await _wait(latency);
    return List<SourceEntry>.unmodifiable(_sources);
  }

  @override
  Future<SearchResponse> search({
    required String query,
    SearchFilters filters = const SearchFilters(),
    String? cursor,
    int pageSize = 10,
  }) async {
    await _wait(latency);
    searchCount += 1;
    lastQuery = query;
    lastFilters = filters;
    lastCursor = cursor;
    final Object? error = failure;
    if (error != null) throw error;

    final int offset = int.tryParse(cursor ?? '0') ?? 0;
    final int size = pageSize <= 0 ? defaultPageSize : pageSize;
    final List<SearchHit> matched = _match(query, filters);
    final List<SearchHit> page =
        matched.skip(offset).take(size).toList(growable: false);
    final String? next = offset + size < matched.length ? '${offset + size}' : null;

    return SearchResponse(
      query: query,
      groups: _group(page, query: query, filters: filters),
      nextCursor: next,
      pendingSources: pendingSources,
    );
  }

  @override
  Future<SourceSearchResult> retrySource({
    required String sourceId,
    required String query,
    SearchFilters filters = const SearchFilters(),
  }) async {
    await _wait(latency);
    final Object? error = failure;
    if (error != null) throw error;
    _failing.remove(sourceId);
    final SourceEntry? source = _sourceById(sourceId);
    final List<SearchHit> hits = _match(query, filters)
        .where((SearchHit hit) => hit.sourceId == sourceId)
        .toList(growable: false);
    return SourceSearchResult(
      sourceId: sourceId,
      sourceName: source?.name ?? (hits.isEmpty ? sourceId : hits.first.sourceName),
      status: SourceSearchStatus.done,
      hits: hits,
    );
  }

  // ------------------------------------------------------------ 内部
  SourceEntry? _sourceById(String id) {
    for (final SourceEntry source in _sources) {
      if (source.id == id) return source;
    }
    return null;
  }

  List<SearchHit> _match(String query, SearchFilters filters) {
    final String needle = query.trim().toLowerCase();
    final List<SearchHit> matched = <SearchHit>[
      for (final SearchHit hit in _corpus)
        if (!_failing.contains(hit.sourceId))
          if (filters.mediaKind == null || hit.mediaKind == filters.mediaKind)
            if (filters.sourceId == null || hit.sourceId == filters.sourceId)
              if (needle.isEmpty || _hitMatches(hit, needle)) hit,
    ];
    switch (filters.sort) {
      case SearchSort.relevance:
        break;
      case SearchSort.latest:
        matched.sort((SearchHit a, SearchHit b) {
          final DateTime left = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final DateTime right = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return right.compareTo(left);
        });
      case SearchSort.title:
        matched.sort((SearchHit a, SearchHit b) =>
            a.work.title.compareTo(b.work.title));
    }
    return matched;
  }

  bool _hitMatches(SearchHit hit, String needle) {
    final Work work = hit.work;
    final List<String> haystack = <String>[
      work.title,
      if (work.author != null) work.author!,
      ...work.tags,
      if (hit.latestText != null) hit.latestText!,
      hit.sourceName,
    ];
    for (final String text in haystack) {
      if (text.toLowerCase().contains(needle)) return true;
    }
    return false;
  }

  List<SourceSearchResult> _group(
    List<SearchHit> hits, {
    required String query,
    required SearchFilters filters,
  }) {
    final List<SourceSearchResult> groups = <SourceSearchResult>[];
    final Set<String> seen = <String>{};

    void addSource(String id, String name) {
      if (!seen.add(id)) return;
      if (_failing.contains(id)) {
        groups.add(SourceSearchResult.failed(sourceId: id, sourceName: name));
        return;
      }
      final List<SearchHit> own = <SearchHit>[
        for (final SearchHit hit in hits)
          if (hit.sourceId == id) hit,
      ];
      groups.add(
        SourceSearchResult(
          sourceId: id,
          sourceName: name,
          status: SourceSearchStatus.done,
          hits: own,
        ),
      );
    }

    for (final SourceEntry source in _sources) {
      if (filters.sourceId != null && source.id != filters.sourceId) continue;
      addSource(source.id, source.name);
    }
    // 语料里没登记在 sources 的源也带上，避免「搜到了但不显示」。
    for (final SearchHit hit in hits) {
      addSource(hit.sourceId, hit.sourceName);
    }
    return groups;
  }
}
