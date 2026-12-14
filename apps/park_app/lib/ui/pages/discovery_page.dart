import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../../domain/repositories/discovery_repository.dart';
import '../tokens/tokens.dart';
import '../widgets/discover_category_chips.dart';
import '../widgets/discover_continue_row.dart';
import '../widgets/discover_ranking_list.dart';
import '../widgets/discover_search_bar.dart';
import '../widgets/discover_skeleton.dart';
import '../widgets/discover_update_grid.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import '../widgets/skeleton.dart';

/// 发现页（`docs/reference-gap-matrix.md` P0：「分类、继续看、更新、榜单、空态/离线态」）。
///
/// 仓库由构造参数注入（provider 接线在 app 层）；页面不认 drift / 网络。
/// 分类切换只在内存里过滤，不重新请求、不整页重建。
class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({
    super.key,
    required this.repository,
    this.onOpenWork,
    this.onOpenCategory,
    this.onOpenSearch,
  });

  final DiscoveryRepository repository;
  final ValueChanged<DiscoveryItem>? onOpenWork;

  /// 「更多」入口：传当前分类 id（`DiscoveryCategory.name`）。
  final ValueChanged<String>? onOpenCategory;
  final VoidCallback? onOpenSearch;

  @override
  State<DiscoveryPage> createState() => DiscoveryPageState();
}

class DiscoveryPageState extends State<DiscoveryPage> {
  late Future<DiscoveryFeed> _feedFuture;
  DiscoveryCategory _category = DiscoveryCategory.all;

  @override
  void initState() {
    super.initState();
    _feedFuture = widget.repository.feed();
  }

  @override
  void didUpdateWidget(covariant DiscoveryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _feedFuture = widget.repository.feed();
    }
  }

  Future<void> _reload() async {
    final Future<DiscoveryFeed> next = widget.repository.feed();
    setState(() {
      _feedFuture = next;
    });
    try {
      await next;
    } catch (_) {
      // 错误态由 FutureBuilder 展示；这里只负责让下拉刷新结束。
    }
  }

  void _selectCategory(DiscoveryCategory category) {
    if (category == _category) return;
    setState(() {
      _category = category;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(DiscoveryCopy.title)),
      body: FutureBuilder<DiscoveryFeed>(
        future: _feedFuture,
        builder: (
          BuildContext context,
          AsyncSnapshot<DiscoveryFeed> snapshot,
        ) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const DelayedSkeleton(child: DiscoverSkeleton());
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: DiscoveryCopy.failure,
              onRetry: _reload,
            );
          }
          final DiscoveryFeed? feed = snapshot.data;
          if (feed == null || feed.isEmpty) {
            return EmptyState(
              icon: Icons.explore_outlined,
              message: DiscoveryCopy.empty,
              actionLabel: DiscoveryCopy.emptyAction,
              onAction: _reload,
            );
          }
          return _buildContent(feed);
        },
      ),
    );
  }

  Widget _buildContent(DiscoveryFeed feed) {
    final List<DiscoveryItem> latest = feed.latestOf(_category);
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: ParkSpacing.xl),
        children: <Widget>[
          Padding(
            padding: ParkSpacing.page,
            child: DiscoverSearchBar(
              onTap: () => widget.onOpenSearch?.call(),
            ),
          ),
          _SectionHeader(
            title: DiscoveryCopy.continueSection,
            onMore: () => widget.onOpenCategory?.call(_category.name),
          ),
          DiscoverContinueRow(
            items: feed.continueReading,
            onTap: widget.onOpenWork,
          ),
          ParkSpacing.gapMd,
          DiscoverCategoryChips(
            selected: _category,
            onChanged: _selectCategory,
          ),
          _SectionHeader(
            title: DiscoveryCopy.latestSection,
            onMore: () => widget.onOpenCategory?.call(_category.name),
          ),
          if (latest.isEmpty)
            _EmptyCategory(onRefresh: _reload)
          else
            DiscoverUpdateGrid(items: latest, onTap: widget.onOpenWork),
          _SectionHeader(
            title: DiscoveryCopy.rankingSection,
            onMore: () => widget.onOpenCategory?.call(_category.name),
          ),
          DiscoverRankingList(
            items: feed.ranking,
            onTap: widget.onOpenWork,
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.onMore});

  final String title;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ParkSpacing.lg,
        ParkSpacing.lg,
        ParkSpacing.lg,
        ParkSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (onMore != null)
            TextButton(onPressed: onMore, child: const Text('更多')),
        ],
      ),
    );
  }
}

class _EmptyCategory extends StatelessWidget {
  const _EmptyCategory({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: ParkSpacing.page,
      child: Column(
        children: <Widget>[
          Text(
            DiscoveryCopy.empty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          ParkSpacing.gapSm,
          TextButton(
            onPressed: onRefresh,
            child: const Text(DiscoveryCopy.emptyAction),
          ),
        ],
      ),
    );
  }
}
