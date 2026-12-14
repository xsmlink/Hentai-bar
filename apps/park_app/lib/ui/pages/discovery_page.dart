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
    // Hentai-Park 式结构：分类 → 站点行 → 作品横滑（`shelves` 只是 latest 的分组视图，
    // 不改仓库契约，所以既有 16 条页面测试继续成立）。
    final List<SourceShelf> shelves = feed.shelves(_category);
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
          if (feed.continueReading.isNotEmpty) ...<Widget>[
            _SectionHeader(
              title: DiscoveryCopy.continueSection,
              onMore: () => widget.onOpenCategory?.call(_category.name),
            ),
            DiscoverContinueRow(
              items: feed.continueReading,
              onTap: widget.onOpenWork,
            ),
            ParkSpacing.gapMd,
          ],
          Padding(
            padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
            child: DiscoverCategoryChips(
              selected: _category,
              onChanged: _selectCategory,
            ),
          ),
          ParkSpacing.gapSm,
          if (shelves.isEmpty)
            _EmptyCategory(onRefresh: _reload)
          else
            for (final SourceShelf shelf in shelves) ...<Widget>[
              _ShelfHeader(
                shelf: shelf,
                onMore: () => widget.onOpenCategory?.call(shelf.sourceId),
              ),
              _ShelfRow(shelf: shelf, onTap: widget.onOpenWork),
              ParkSpacing.gapMd,
            ],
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

/// 站点行头：图标 + 源名 + 「进入」入口（照 Hentai-Park：一行一个源）。
class _ShelfHeader extends StatelessWidget {
  const _ShelfHeader({required this.shelf, required this.onMore});

  final SourceShelf shelf;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg, vertical: ParkSpacing.xs),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: ParkRadius.button / 2,
            backgroundColor: colors.primaryContainer,
            child: Text(
              shelf.sourceName.characters.isNotEmpty ? shelf.sourceName.characters.first : '?',
              style: TextStyle(fontSize: ParkFontSize.aux, color: colors.onPrimaryContainer),
            ),
          ),
          ParkSpacing.hGapSm,
          Expanded(
            child: Text(
              shelf.sourceName,
              style: Theme.of(context).textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (shelf.notice != null)
            Text(
              shelf.notice!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.outline),
            ),
          TextButton(
            key: ValueKey<String>('shelf-enter-${shelf.sourceId}'),
            onPressed: onMore,
            child: const Text('进入'),
          ),
        ],
      ),
    );
  }
}

/// 站点行：作品横滑（卡片标题 + 作者/页数 + 标签，横向滚动）。
class _ShelfRow extends StatelessWidget {
  const _ShelfRow({required this.shelf, required this.onTap});

  final SourceShelf shelf;
  final ValueChanged<DiscoveryItem>? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
        itemCount: shelf.items.length,
        separatorBuilder: (BuildContext context, int index) => ParkSpacing.hGapMd,
        itemBuilder: (BuildContext context, int index) {
          final DiscoveryItem item = shelf.items[index];
          return SizedBox(
            width: 150,
            child: DiscoverUpdateGrid.cardFor(context, item, () => onTap?.call(item), showSource: false),
          );
        },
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
