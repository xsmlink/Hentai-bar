import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/models/catalog_source.dart';
import '../../domain/models/subscription.dart';
import 'history_page.dart';
import 'settings_page.dart';
import 'subscriptions_page.dart';
import '../../domain/models/failure_copy.dart';
import '../../domain/models/library_entry.dart';
import '../../domain/models/view_options.dart';
import '../../domain/shelf_sort.dart';
import '../tokens/tokens.dart';
import '../widgets/error_view.dart';
import '../widgets/park_empty_state.dart';
import '../widgets/park_filter_pill.dart';
import '../widgets/reveal_in.dart';
import '../widgets/skeleton.dart';
import '../widgets/work_tiles.dart';

/// 书架：收藏 + 最近阅读两个 Tab，网格 / 列表切换（`SPEC.md` 第 10 章第 7 页）。
class ShelfPage extends ConsumerWidget {
  const ShelfPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ShelfLayout layout = ref.watch(shelfLayoutProvider);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          // HentaiPark 的收藏页：大标题就是 Tab（收藏 / 更新），右侧一排操作。
          titleSpacing: ParkSpacing.lg,
          title: const _ShelfTitleTabs(),
          actions: <Widget>[
            // Aa：直接进「阅读」设置（字号/行距），对齐 HentaiPark 的字体快捷键
            TextButton(
              key: const ValueKey<String>('shelf-font'),
              onPressed: () => Navigator.of(context)
                  .pushNamed(ParkRoutes.settingsSection(SettingsSection.reading)),
              child: const Text('Aa'),
            ),
            PopupMenuButton<ShelfSort>(
              key: const ValueKey<String>('shelf-sort'),
              tooltip: '排序',
              icon: const Icon(Icons.sort),
              initialValue: ref.watch(shelfSortProvider),
              onSelected: (ShelfSort next) =>
                  ref.read(shelfSortProvider.notifier).state = next,
              itemBuilder: (BuildContext context) => const <PopupMenuEntry<ShelfSort>>[
                PopupMenuItem<ShelfSort>(value: ShelfSort.recent, child: Text('最近阅读')),
                PopupMenuItem<ShelfSort>(value: ShelfSort.title, child: Text('按标题')),
              ],
            ),
            IconButton(
              tooltip: '搜索',
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.of(context).pushNamed(ParkRoutes.search),
            ),
            _LayoutToggle(
              layout: layout,
              onChanged: (ShelfLayout next) =>
                  ref.read(shelfLayoutProvider.notifier).state = next,
            ),
            IconButton(
              tooltip: '源与插件',
              icon: const Icon(Icons.more_vert),
              onPressed: () => Navigator.of(context).pushNamed(ParkRoutes.sources),
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            _ShelfFilterRow(),
            Expanded(
              child: TabBarView(
          children: <Widget>[
            _FavoritesTab(
              asyncEntries: ref.watch(favoritesProvider),
              layout: layout,
              groups: ref.watch(groupsProvider).valueOrNull ?? const <String>[],
              group: ref.watch(shelfGroupFilterProvider),
              onGroupChanged: (String? g) =>
                  ref.read(shelfGroupFilterProvider.notifier).state = g,
              onRetry: () {
                ref.invalidate(favoritesProvider);
                ref.invalidate(groupsProvider);
              },
            ),
            SubscriptionsPage(
              onOpenWork: (Subscription s) =>
                  Navigator.of(context).pushNamed(ParkRoutes.work(s.sourceId, s.work.id)),
            ),
            _ShelfTab(
              asyncEntries: ref.watch(recentProvider),
              layout: layout,
              onRetry: () => ref.invalidate(recentProvider),
            ),
            const HistoryPage(embedded: true),
              ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 收藏页顶部的大标题 Tab（收藏 / 更新 / 最近 / 历史），选中项加粗。
class _ShelfTitleTabs extends StatelessWidget {
  const _ShelfTitleTabs();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      dividerColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      padding: EdgeInsets.zero,
      labelPadding: EdgeInsets.only(right: ParkSpacing.lg),
      labelStyle: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelStyle:
          theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      tabs: const <Widget>[
        Tab(text: '收藏'),
        Tab(text: '更新'),
        Tab(text: '最近'),
        Tab(text: '历史'),
      ],
    );
  }
}

/// 收藏页的三枚筛选胶囊：全部域 / 全部站点 / 全部分类（点开是选择面板）。
class _ShelfFilterRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MediaKind? kind = ref.watch(shelfMediaKindProvider);
    final String? sourceId = ref.watch(shelfSourceFilterProvider);
    final String? group = ref.watch(shelfGroupFilterProvider);
    final List<CatalogSource> sources =
        ref.watch(installedSourcesProvider).valueOrNull ?? const <CatalogSource>[];
    final List<String> groups = ref.watch(groupsProvider).valueOrNull ?? const <String>[];

    String sourceName = '全部站点';
    for (final CatalogSource s in sources) {
      if (s.key == sourceId) sourceName = s.name;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(
          ParkSpacing.lg, ParkSpacing.xs, ParkSpacing.lg, ParkSpacing.sm),
      child: Row(
        children: <Widget>[
          ParkFilterPill(
            key: const ValueKey<String>('shelf-filter-domain'),
            label: '全部域',
            value: kind == null ? '' : _kindLabel(kind),
            onTap: () => _pickDomain(context, ref),
          ),
          ParkSpacing.hGapSm,
          ParkFilterPill(
            key: const ValueKey<String>('shelf-filter-source'),
            label: '全部站点',
            value: sourceId == null ? '' : sourceName,
            onTap: () => _pickSource(context, ref, sources),
          ),
          ParkSpacing.hGapSm,
          ParkFilterPill(
            key: const ValueKey<String>('shelf-filter-group'),
            label: '全部分类',
            value: group ?? '',
            onTap: () => _pickGroup(context, ref, groups),
          ),
        ],
      ),
    );
  }

  static String _kindLabel(MediaKind kind) => switch (kind) {
        MediaKind.comic => '漫画',
        MediaKind.novel => '小说',
        MediaKind.video => '视频',
      };

  Future<void> _pickDomain(BuildContext context, WidgetRef ref) async {
    final MediaKind? picked = await showModalBottomSheet<MediaKind?>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const ValueKey<String>('pick-domain-all'),
              title: const Text('全部域'),
              onTap: () => Navigator.of(context).pop(),
            ),
            for (final MediaKind kind in MediaKind.values)
              ListTile(
                key: ValueKey<String>('pick-domain-${kind.wire}'),
                title: Text(_kindLabel(kind)),
                onTap: () => Navigator.of(context).pop(kind),
              ),
          ],
        ),
      ),
    );
    ref.read(shelfMediaKindProvider.notifier).state = picked;
  }

  Future<void> _pickSource(
    BuildContext context,
    WidgetRef ref,
    List<CatalogSource> sources,
  ) async {
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const ValueKey<String>('pick-source-all'),
              title: const Text('全部站点'),
              onTap: () => Navigator.of(context).pop(''),
            ),
            for (final CatalogSource s in sources)
              ListTile(
                key: ValueKey<String>('pick-source-${s.key}'),
                title: Text(s.name),
                onTap: () => Navigator.of(context).pop(s.key),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    ref.read(shelfSourceFilterProvider.notifier).state = picked.isEmpty ? null : picked;
  }

  Future<void> _pickGroup(BuildContext context, WidgetRef ref, List<String> groups) async {
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              key: const ValueKey<String>('pick-group-all'),
              title: const Text('全部分类'),
              onTap: () => Navigator.of(context).pop(''),
            ),
            for (final String g in groups)
              ListTile(
                key: ValueKey<String>('pick-group-$g'),
                title: Text(g),
                onTap: () => Navigator.of(context).pop(g),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    ref.read(shelfGroupFilterProvider.notifier).state = picked.isEmpty ? null : picked;
  }
}

class _LayoutToggle extends StatelessWidget {
  const _LayoutToggle({required this.layout, required this.onChanged});

  final ShelfLayout layout;
  final ValueChanged<ShelfLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ShelfLayout>(
      showSelectedIcon: false,
      segments: const <ButtonSegment<ShelfLayout>>[
        ButtonSegment<ShelfLayout>(
          value: ShelfLayout.grid,
          icon: Icon(Icons.grid_view_rounded),
          tooltip: '网格视图',
        ),
        ButtonSegment<ShelfLayout>(
          value: ShelfLayout.list,
          icon: Icon(Icons.view_list_rounded),
          tooltip: '列表视图',
        ),
      ],
      selected: <ShelfLayout>{layout},
      onSelectionChanged: (Set<ShelfLayout> selection) =>
          onChanged(selection.first),
    );
  }
}

/// 收藏 Tab：顶部一行分组 chips（全部 + 各分组），按分组过滤；长按卡片改分组。
class _FavoritesTab extends ConsumerWidget {
  const _FavoritesTab({
    required this.asyncEntries,
    required this.layout,
    required this.groups,
    required this.group,
    required this.onGroupChanged,
    required this.onRetry,
  });

  final AsyncValue<List<LibraryEntry>> asyncEntries;
  final ShelfLayout layout;
  final List<String> groups;
  final String? group;
  final ValueChanged<String?> onGroupChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<LibraryEntry> all = asyncEntries.valueOrNull ?? const <LibraryEntry>[];
    final MediaKind? kind = ref.watch(shelfMediaKindProvider);
    final String? sourceId = ref.watch(shelfSourceFilterProvider);
    final List<LibraryEntry> filtered = all.where((LibraryEntry e) {
      if (kind != null && e.work.mediaKind != kind) return false;
      if (sourceId != null && e.sourceId != sourceId) return false;
      if (group != null && e.groupId != group) return false;
      return true;
    }).toList();
    final ShelfSort sort = ref.watch(shelfSortProvider);
    final List<LibraryEntry> visible = sortShelfEntries(filtered, sort);
    return Column(
      children: <Widget>[
        if (groups.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: ParkSpacing.lg),
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.only(right: ParkSpacing.sm, top: ParkSpacing.xs),
                  child: ChoiceChip(
                    key: const ValueKey<String>('group-all'),
                    label: const Text('全部'),
                    selected: group == null,
                    onSelected: (_) => onGroupChanged(null),
                  ),
                ),
                for (final String g in groups)
                  Padding(
                    padding: EdgeInsets.only(right: ParkSpacing.sm, top: ParkSpacing.xs),
                    child: ChoiceChip(
                      key: ValueKey<String>('group-$g'),
                      label: Text(g),
                      selected: group == g,
                      onSelected: (_) => onGroupChanged(g),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: _ShelfTab(
            asyncEntries: asyncEntries,
            layout: layout,
            onRetry: onRetry,
            entriesOverride: asyncEntries.hasValue ? visible : null,
            onLongPressEntry: (LibraryEntry entry) =>
                _pickGroup(context, ref, entry, groups),
          ),
        ),
      ],
    );
  }

  Future<void> _pickGroup(
    BuildContext context,
    WidgetRef ref,
    LibraryEntry entry,
    List<String> groups,
  ) async {
    final TextEditingController controller =
        TextEditingController(text: entry.groupId ?? '');
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('移动分组'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: '分组名',
            hintText: '留空 = 默认分组',
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    try {
      await moveToGroup(ref, entry, result.isEmpty ? null : result);
    } catch (_) {
      if (!context.mounted) return;
      _showNotice(context, FailureCopy.generic);
    }
  }
}

class _ShelfTab extends ConsumerWidget {
  const _ShelfTab({
    required this.asyncEntries,
    required this.layout,
    required this.onRetry,
    this.entriesOverride,
    this.onLongPressEntry,
  });

  final AsyncValue<List<LibraryEntry>> asyncEntries;
  final ShelfLayout layout;
  final VoidCallback onRetry;

  /// 过滤后的条目（分组筛选时由上层给）；为空时用 [asyncEntries] 的原始列表。
  final List<LibraryEntry>? entriesOverride;
  final ValueChanged<LibraryEntry>? onLongPressEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return asyncEntries.when(
      loading: () => const DelayedSkeleton(child: GridSkeleton()),
      error: (Object error, StackTrace stackTrace) =>
          ErrorView(onRetry: onRetry),
      data: (List<LibraryEntry> raw) {
        final List<LibraryEntry> entries = entriesOverride ?? raw;
        if (entries.isEmpty) {
          return ParkEmptyState(
            icon: Icons.bookmarks_outlined,
            title: '还没有收藏',
            hint: '在作品详情页点「收藏」，作品就会出现在这里',
            actionLabel: '去装源',
            onAction: () => Navigator.of(context).pushNamed(ParkRoutes.sources),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => onRetry(),
          child: layout == ShelfLayout.grid
              ? _EntryGrid(entries: entries, onLongPress: onLongPressEntry)
              : _EntryList(entries: entries, onLongPress: onLongPressEntry),
        );
      },
    );
  }
}

class _EntryGrid extends ConsumerWidget {
  const _EntryGrid({required this.entries, this.onLongPress});

  final List<LibraryEntry> entries;
  final ValueChanged<LibraryEntry>? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GridView.builder(
      padding: ParkSpacing.page,
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ParkGrid.shelfColumns,
        mainAxisSpacing: ParkSpacing.md,
        crossAxisSpacing: ParkSpacing.md,
        childAspectRatio: ParkGrid.shelfAspectRatio,
      ),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) {
        final LibraryEntry entry = entries[index];
        return GestureDetector(
          onLongPress: onLongPress == null ? null : () => onLongPress!(entry),
          child: RevealIn(
            child: WorkGridCard(
              entry: entry,
              onOpen: () => _openDetail(context, entry),
              onToggleFavorite: () => _toggleFavorite(context, ref, entry),
            ),
          ),
        );
      },
    );
  }
}

class _EntryList extends ConsumerWidget {
  const _EntryList({required this.entries, this.onLongPress});

  final List<LibraryEntry> entries;
  final ValueChanged<LibraryEntry>? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      padding: ParkSpacing.page,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: entries.length,
      separatorBuilder: (BuildContext context, int index) => ParkSpacing.gapSm,
      itemBuilder: (BuildContext context, int index) {
        final LibraryEntry entry = entries[index];
        return GestureDetector(
          onLongPress: onLongPress == null ? null : () => onLongPress!(entry),
          child: RevealIn(
            child: WorkListRow(
              entry: entry,
              onOpen: () => _openDetail(context, entry),
              onToggleFavorite: () => _toggleFavorite(context, ref, entry),
            ),
          ),
        );
      },
    );
  }
}

void _openDetail(BuildContext context, LibraryEntry entry) {
  Navigator.of(context).pushNamed(ParkRoutes.work(entry.sourceId, entry.work.id));
}

Future<void> _toggleFavorite(
  BuildContext context,
  WidgetRef ref,
  LibraryEntry entry,
) async {
  try {
    await toggleFavorite(ref, entry);
  } catch (_) {
    if (!context.mounted) return;
    _showNotice(context, FailureCopy.generic);
  }
}

void _showNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
