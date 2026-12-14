import 'package:park_protocol/park_protocol.dart';

/// 搜索结果的排序方式。
enum SearchSort {
  relevance('相关'),
  latest('最新'),
  title('标题');

  const SearchSort(this.label);

  final String label;
}

/// 搜索筛选条件。不可变，改条件就整体换一份。
class SearchFilters {
  const SearchFilters({
    this.mediaKind,
    this.sourceId,
    this.sort = SearchSort.relevance,
  });

  /// 只看某类媒体；null = 全部。
  final MediaKind? mediaKind;

  /// 只看某个源；null = 全部源。
  final String? sourceId;
  final SearchSort sort;

  bool get isEmpty =>
      mediaKind == null && sourceId == null && sort == SearchSort.relevance;

  SearchFilters withMediaKind(MediaKind? kind) => SearchFilters(
        mediaKind: kind,
        sourceId: sourceId,
        sort: sort,
      );

  SearchFilters withSource(String? id) => SearchFilters(
        mediaKind: mediaKind,
        sourceId: id,
        sort: sort,
      );

  SearchFilters withSort(SearchSort next) => SearchFilters(
        mediaKind: mediaKind,
        sourceId: sourceId,
        sort: next,
      );

  @override
  bool operator ==(Object other) =>
      other is SearchFilters &&
      other.mediaKind == mediaKind &&
      other.sourceId == sourceId &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(mediaKind, sourceId, sort);
}

/// 单个源的搜索状态：完成 / 失败 / 仍在搜索。
enum SourceSearchStatus { done, failed, pending }

/// 一条搜索结果。
class SearchHit {
  const SearchHit({
    required this.sourceId,
    required this.sourceName,
    required this.work,
    this.latestText,
    this.updatedAt,
  });

  final String sourceId;
  final String sourceName;
  final Work work;

  /// 「第 12 话」这类展示用上下文。
  final String? latestText;

  /// 更新时间的展示口径（排序「最新」用）。
  final DateTime? updatedAt;

  MediaKind get mediaKind => work.mediaKind;

  @override
  String toString() => 'SearchHit($sourceId/${work.id})';
}

/// 一个源这一页的搜索结果。
class SourceSearchResult {
  const SourceSearchResult({
    required this.sourceId,
    required this.sourceName,
    required this.status,
    this.hits = const <SearchHit>[],
    this.hint,
  });

  const SourceSearchResult.failed({
    required String sourceId,
    required String sourceName,
    String? hint,
  })  : this(
          sourceId: sourceId,
          sourceName: sourceName,
          status: SourceSearchStatus.failed,
          hint: hint,
        );

  final String sourceId;
  final String sourceName;
  final SourceSearchStatus status;
  final List<SearchHit> hits;

  /// 给用户看的一句话（不是错误码）。
  final String? hint;

  bool get failed => status == SourceSearchStatus.failed;
  int get hitCount => hits.length;

  SourceSearchResult withHits(List<SearchHit> next) => SourceSearchResult(
        sourceId: sourceId,
        sourceName: sourceName,
        status: SourceSearchStatus.done,
        hits: next,
      );

  SourceSearchResult copyWith({
    SourceSearchStatus? status,
    List<SearchHit>? hits,
    String? hint,
  }) {
    return SourceSearchResult(
      sourceId: sourceId,
      sourceName: sourceName,
      status: status ?? this.status,
      hits: hits ?? this.hits,
      hint: hint ?? this.hint,
    );
  }
}

/// 一次聚合搜索的一页结果。
class SearchResponse {
  const SearchResponse({
    required this.query,
    required this.groups,
    this.nextCursor,
    this.pendingSources = 0,
  });

  const SearchResponse.empty({this.query = ''})
      : groups = const <SourceSearchResult>[],
        nextCursor = null,
        pendingSources = 0;

  final String query;

  /// 按源分组（保持源的稳定顺序）。
  final List<SourceSearchResult> groups;

  /// 下一页游标；null 表示没有更多。
  final String? nextCursor;

  /// 仍在搜索的源数量（`SPEC.md` 10 章第 2 页「N 个源仍在搜索」）。
  final int pendingSources;

  bool get hasMore => nextCursor != null;

  int get totalHits =>
      groups.fold(0, (int sum, SourceSearchResult g) => sum + g.hitCount);

  /// 合并视图：按源顺序拼平。
  List<SearchHit> get mergedHits => <SearchHit>[
        for (final SourceSearchResult group in groups) ...group.hits,
      ];

  bool get isEmpty =>
      pendingSources == 0 &&
      groups.every((SourceSearchResult g) => g.hitCount == 0);

  /// 追加下一页：同源结果拼在一起，游标换成下一页的。
  SearchResponse append(SearchResponse next) {
    final Map<String, SourceSearchResult> bySource =
        <String, SourceSearchResult>{
      for (final SourceSearchResult group in groups) group.sourceId: group,
    };
    for (final SourceSearchResult group in next.groups) {
      final SourceSearchResult? existing = bySource[group.sourceId];
      if (existing == null) {
        bySource[group.sourceId] = group;
      } else {
        bySource[group.sourceId] = existing.withHits(
          <SearchHit>[...existing.hits, ...group.hits],
        );
      }
    }
    return SearchResponse(
      query: query,
      groups: bySource.values.toList(growable: false),
      nextCursor: next.nextCursor,
      pendingSources: next.pendingSources,
    );
  }

  /// 替换某一组（单源重试用）。
  SearchResponse replaceGroup(SourceSearchResult group) {
    return SearchResponse(
      query: query,
      groups: <SourceSearchResult>[
        for (final SourceSearchResult existing in groups)
          existing.sourceId == group.sourceId ? group : existing,
      ],
      nextCursor: nextCursor,
      pendingSources: pendingSources,
    );
  }

  SearchResponse withPending(int pending) => SearchResponse(
        query: query,
        groups: groups,
        nextCursor: nextCursor,
        pendingSources: pending,
      );
}

/// 搜索页的人话文案。
abstract final class SearchCopy {
  static const String title = '搜索';
  static const String hint = '输入关键词，回车开始搜索';
  static const String submit = '搜索';
  static const String historyTitle = '搜索历史';
  static const String historyClear = '清空';
  static const String historyEmpty = '还没有搜索记录。';
  static const String loading = '正在搜索各源…';
  static const String loadMore = '加载更多';
  static const String merged = '合并视图';
  static const String grouped = '按源分组';
  static const String empty = '没有找到，换个关键词试试。';
  static const String emptyAction = '换个关键词';
  static const String failure = '搜索没能完成，稍后重试一下。';
  static const String retry = '重试';
  static const String sourceFailed = '此源失败';
  static const String sourceRetry = '重试';
  static const String pendingSourcesSuffix = '个源仍在搜索';
  static const String filterMedia = '媒体';
  static const String filterSource = '源';
  static const String filterSort = '排序';
  static const String allMedia = '全部';
  static const String allSources = '全部源';
}

/// 「N 个源仍在搜索」。
String formatPendingSources(int pending) =>
    '$pending ${SearchCopy.pendingSourcesSuffix}';
