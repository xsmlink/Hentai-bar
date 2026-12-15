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
import '../widgets/park_empty_state.dart';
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

  /// 来源筛选（null = 全部站点）。
  String? _sourceId;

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
          _feed = snapshot.data;
          if (snapshot.hasError) {
            return ErrorView(
              message: DiscoveryCopy.failure,
              onRetry: _reload,
            );
          }
          final DiscoveryFeed? feed = snapshot.data;
          if (feed == null || feed.isEmpty) {
            // App 不再带演示作品：没装源时直接告诉用户去哪儿装
            return ParkEmptyState(
              key: const ValueKey<String>('discovery-empty'),
              icon: Icons.explore_outlined,
              title: '还没有内容',
              hint: '去「我的 → 站点」填源索引地址，再安装几个源',
              actionLabel: DiscoveryCopy.emptyAction,
              onAction: _reload,
            );
          }
          return _buildContent(feed);
        },
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context) async {
    final DiscoveryCategory? next = await showModalBottomSheet<DiscoveryCategory>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final DiscoveryCategory c in DiscoveryCategory.values)
              ListTile(
                key: ValueKey<String>('pick-category-${c.name}'),
                title: Text(c.label),
                trailing: c == _category ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(c),
              ),
          ],
        ),
      ),
    );
    if (next != null) _selectCategory(next);
  }

  Future<void> _pickSource(BuildContext context, DiscoveryFeed feed) async {
    final List<SourceShelf> shelves = feed.shelves(_category);
    final String? next = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const ValueKey<String>('pick-source-all'),
              title: const Text('全部站点'),
              trailing: _sourceId == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(''),
            ),
            for (final SourceShelf shelf in shelves)
              ListTile(
                key: ValueKey<String>('pick-source-${shelf.sourceId}'),
                title: Text(shelf.sourceName),
                trailing: _sourceId == shelf.sourceId ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(shelf.sourceId),
              ),
          ],
        ),
      ),
    );
    if (next == null) return;
    setState(() => _sourceId = next.isEmpty ? null : next);
  }

  String _sourceNameOf(String sourceId) {
    for (final SourceShelf s in _feed?.shelves(_category) ?? const <SourceShelf>[]) {
      if (s.sourceId == sourceId) return s.sourceName;
    }
    return sourceId;
  }

  DiscoveryFeed? _feed;

  Widget _buildContent(DiscoveryFeed feed) {
    // Hentai-Park 式结构：分类 → 站点行 → 作品横滑（`shelves` 只是 latest 的分组视图，
    // 不改仓库契约，所以既有 16 条页面测试继续成立）。
    final List<SourceShelf> allShelves = feed.shelves(_category);
    final List<SourceShelf> shelves = _sourceId == null
        ? allShelves
        : allShelves.where((SourceShelf s) => s.sourceId == _sourceId).toList();
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: ParkSpacing.xl),
        children: <Widget>[
          // 第一排：内容类型 / 来源（对齐 HentaiPark 顶部两排筛选）
          Padding(
            padding: EdgeInsets.fromLTRB(
                ParkSpacing.lg, ParkSpacing.sm, ParkSpacing.lg, ParkSpacing.xs),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _FilterButton(
                    key: const ValueKey<String>('filter-category'),
                    label: '内容类型',
                    value: _category == DiscoveryCategory.all ? '全部' : _category.label,
                    onTap: () => _pickCategory(context),
                  ),
                ),
                ParkSpacing.hGapSm,
                Expanded(
                  child: _FilterButton(
                    key: const ValueKey<String>('filter-source'),
                    label: '站点',
                    value: _sourceId == null ? '全部' : _sourceNameOf(_sourceId!),
                    onTap: () => _pickSource(context, feed),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: ParkSpacing.page,
            child: DiscoverSearchBar(
              onTap: () => widget.onOpenSearch?.call(),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
            child: Text(
              '聚合搜索：全部内容、全部类型',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          ParkSpacing.gapMd,
          Padding(
            padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
            child: Row(
              children: <Widget>[
                Text('全部站点', style: Theme.of(context).textTheme.headlineSmall),
                const Spacer(),
                TextButton(
                  onPressed: () => widget.onOpenSearch?.call(),
                  child: const Text('查看全部 >'),
                ),
              ],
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
          // 眼睛 = 站点作品数（对齐 HentaiPark 站点行：图标 + 名称 + 眼睛 + 进入）
          Icon(Icons.visibility_outlined, size: ParkIconSize.sm, color: colors.onSurfaceVariant),
          SizedBox(width: ParkSpacing.xs),
          Text('${shelf.items.length}', style: Theme.of(context).textTheme.labelSmall),
          SizedBox(width: ParkSpacing.sm),
          OutlinedButton(
            key: ValueKey<String>('shelf-enter-${shelf.sourceId}'),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: ParkSpacing.md),
              minimumSize: const Size(0, 30),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const StadiumBorder(),
            ),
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

/// 顶部筛选按钮（HentaiPark 的双排筛选：小标题 + 当前值 + 下拉箭头）。
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: ParkRadius.buttonBorder,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
            horizontal: ParkSpacing.md, vertical: ParkSpacing.sm),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: ParkRadius.buttonBorder,
          border: Border.all(color: colors.outlineVariant, width: ParkLayers.hairline),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: Theme.of(context).textTheme.labelSmall),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(Icons.keyboard_arrow_down, size: ParkIconSize.sm),
          ],
        ),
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
