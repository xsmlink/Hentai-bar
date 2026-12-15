import 'package:material_ui/material_ui.dart';

import '../../domain/models/search_result.dart';
import '../../domain/models/source_entry.dart';
import '../../domain/repositories/search_repository.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import '../widgets/search_filters_bar.dart';
import '../widgets/search_group_section.dart';
import '../widgets/search_history_chips.dart';
import '../widgets/search_input_field.dart';
import '../widgets/search_result_tile.dart';
import '../widgets/skeleton.dart';

/// 聚合搜索页（`docs/reference-gap-matrix.md` P0：「搜索历史、筛选、分页、分组/合并」）。
///
/// - 只有提交（回车 / 点「搜索」）才查询；
/// - 单源失败只影响该组（「此源失败 · 重试」），不拖垮整页；
/// - 有源仍在搜索时显示「N 个源仍在搜索」；
/// - 分页用「加载更多」，合并视图与按源分组可切换。
class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.repository,
    this.initialQuery = '',
    this.initialHistory = const <String>[],
    this.onOpenHit,
    this.pageSize = 10,
    this.maxHistory = 8,
    this.onHistoryChanged,
  });

  final SearchRepository repository;
  final String initialQuery;

  /// 初始搜索历史（持久化由 app 层负责；这里只吃一份内存快照）。
  final List<String> initialHistory;
  final ValueChanged<SearchHit>? onOpenHit;

  /// 搜索历史变化（新词置顶 / 清空）时回调，宿主负责持久化。
  final ValueChanged<List<String>>? onHistoryChanged;
  final int pageSize;
  final int maxHistory;

  @override
  State<SearchPage> createState() => SearchPageState();
}

class SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final List<String> _history = <String>[];

  List<SourceEntry> _sources = const <SourceEntry>[];
  SearchFilters _filters = const SearchFilters();
  SearchResponse? _response;
  Object? _error;
  bool _loading = false;
  bool _loadingMore = false;
  bool _merged = false;

  String get _query => _controller.text.trim();

  @override
  void initState() {
    super.initState();
    _history.addAll(widget.initialHistory.take(widget.maxHistory));
    _loadSources();
    final String initial = widget.initialQuery.trim();
    if (initial.isNotEmpty) {
      _controller.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) => _run(initial));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadSources() async {
    try {
      final List<SourceEntry> sources = await widget.repository.sources();
      if (!mounted) return;
      setState(() => _sources = sources);
    } catch (_) {
      // 源列表拿不到只是筛选少一项，不影响搜索本身。
    }
  }

  Future<void> _run(String raw) async {
    final String query = raw.trim();
    if (_controller.text != query) _controller.text = query;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
      _response = null;
    });
    if (query.isNotEmpty) _remember(query);
    try {
      final SearchResponse response = await widget.repository.search(
        query: query,
        filters: _filters,
        pageSize: widget.pageSize,
      );
      if (!mounted) return;
      setState(() {
        _response = response;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _remember(String query) {
    _history.remove(query);
    _history.insert(0, query);
    if (_history.length > widget.maxHistory) {
      _history.removeRange(widget.maxHistory, _history.length);
    }
    widget.onHistoryChanged?.call(List<String>.unmodifiable(_history));
  }

  void _clearHistory() {
    setState(_history.clear);
    widget.onHistoryChanged?.call(const <String>[]);
  }

  void _reset() {
    setState(() {
      _controller.clear();
      _response = null;
      _error = null;
      _loading = false;
      _loadingMore = false;
    });
  }

  void _applyFilters(SearchFilters next) {
    if (next == _filters) return;
    setState(() => _filters = next);
    if (_response != null || _error != null) _run(_query);
  }

  Future<void> _loadMore() async {
    final SearchResponse? current = _response;
    if (current == null || !current.hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final SearchResponse next = await widget.repository.search(
        query: current.query,
        filters: _filters,
        cursor: current.nextCursor,
        pageSize: widget.pageSize,
      );
      if (!mounted) return;
      setState(() {
        _response = current.append(next);
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _retrySource(SourceSearchResult group) async {
    try {
      final SourceSearchResult retried = await widget.repository.retrySource(
        sourceId: group.sourceId,
        query: _query,
        filters: _filters,
      );
      if (!mounted) return;
      setState(() => _response = _response?.replaceGroup(retried));
    } catch (_) {
      if (!mounted) return;
      setState(() {}); // 失败保持「此源失败」，用户可再点一次。
    }
  }

  @override
  Widget build(BuildContext context) {
    final SearchResponse? response = _response;
    final bool showHistory = !_loading && response == null && _error == null;
    return Scaffold(
      appBar: AppBar(
        title: const Text(SearchCopy.title),
        actions: <Widget>[
          if (response != null && !response.isEmpty)
            IconButton(
              tooltip: _merged ? SearchCopy.grouped : SearchCopy.merged,
              onPressed: () => setState(() => _merged = !_merged),
              icon: Icon(
                _merged
                    ? Icons.view_list_rounded
                    : Icons.dynamic_feed_rounded,
              ),
            ),
          ParkSpacing.hGapXs,
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SearchInputField(controller: _controller, onSubmit: _run),
          if (showHistory)
            Expanded(
              child: ListView(
                children: <Widget>[
                  SearchHistoryChips(
                    items: _history,
                    onSelect: (String query) {
                      _controller.text = query;
                      _run(query);
                    },
                    onClear: _clearHistory,
                  ),
                ],
              ),
            )
          else ...<Widget>[
            SearchFiltersBar(
              sources: _sources,
              filters: _filters,
              onChanged: _applyFilters,
            ),
            if (response != null && response.pendingSources > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ParkSpacing.lg,
                  ParkSpacing.sm,
                  ParkSpacing.lg,
                  0,
                ),
                child: Text(
                  formatPendingSources(response.pendingSources),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Expanded(child: _results()),
          ],
        ],
      ),
    );
  }

  Widget _results() {
    if (_loading && _response == null) {
      return const DelayedSkeleton(child: ListSkeleton(count: 4));
    }
    if (_error != null && _response == null) {
      return ErrorView(
        message: SearchCopy.failure,
        onRetry: () => _run(_controller.text),
      );
    }
    final SearchResponse? response = _response;
    if (response == null) {
      return const EmptyState(
        icon: Icons.search_rounded,
        message: SearchCopy.hint,
      );
    }
    if (response.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        message: SearchCopy.empty,
        actionLabel: SearchCopy.emptyAction,
        onAction: _reset,
      );
    }
    return ListView(
      padding: EdgeInsets.only(bottom: ParkSpacing.xl),
      children: <Widget>[
        ..._merged ? _mergedView(response) : _groupedView(response),
        _footer(response),
      ],
    );
  }

  List<Widget> _groupedView(SearchResponse response) {
    return <Widget>[
      for (final SourceSearchResult group in response.groups)
        SearchGroupSection(
          group: group,
          onOpenHit: widget.onOpenHit,
          onRetrySource: group.failed ? () => _retrySource(group) : null,
        ),
    ];
  }

  List<Widget> _mergedView(SearchResponse response) {
    return <Widget>[
      for (final SourceSearchResult group in response.groups)
        if (group.failed)
          SearchGroupSection(
            group: group,
            onRetrySource: () => _retrySource(group),
          ),
      for (final SearchHit hit in response.mergedHits)
        SearchResultTile(
          hit: hit,
          onTap: widget.onOpenHit == null
              ? null
              : () => widget.onOpenHit!(hit),
        ),
    ];
  }

  Widget _footer(SearchResponse response) {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(ParkSpacing.lg),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!response.hasMore) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(ParkSpacing.lg),
      child: Center(
        child: TextButton(
          onPressed: _loadMore,
          child: const Text(SearchCopy.loadMore),
        ),
      ),
    );
  }
}
