import '../models/search_result.dart';
import '../models/source_entry.dart';

/// 聚合搜索：跨源并发搜索 + 分页 + 单源重试。
///
/// 页面只认这个接口；`sourceIds` / 游标都是不透明字符串（`SPEC.md` 4.2 feed 游标口径）。
abstract interface class SearchRepository {
  /// 可搜索的源列表（筛选用）。
  Future<List<SourceEntry>> sources();

  /// 搜索一页。`query` 为空表示「不限关键词」（发现式浏览）。
  Future<SearchResponse> search({
    required String query,
    SearchFilters filters = const SearchFilters(),
    String? cursor,
    int pageSize = 10,
  });

  /// 单独重试某个失败的源（成功返回该源的完成态）。
  Future<SourceSearchResult> retrySource({
    required String sourceId,
    required String query,
    SearchFilters filters = const SearchFilters(),
  });
}
