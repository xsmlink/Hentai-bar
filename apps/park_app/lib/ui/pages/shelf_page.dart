import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/models/subscription.dart';
import 'history_page.dart';
import 'subscriptions_page.dart';
import '../../domain/models/failure_copy.dart';
import '../../domain/models/library_entry.dart';
import '../../domain/models/view_options.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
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
          title: const Text('书架'),
          actions: <Widget>[
            _LayoutToggle(
              layout: layout,
              onChanged: (ShelfLayout next) =>
                  ref.read(shelfLayoutProvider.notifier).state = next,
            ),
            ParkSpacing.hGapXs,
          ],
          bottom: const TabBar(
            tabs: <Widget>[
              Tab(text: '收藏'),
              Tab(text: '订阅'),
              Tab(text: '最近阅读'),
              Tab(text: '历史'),
            ],
          ),
        ),
        body: TabBarView(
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
    );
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
    final List<LibraryEntry> filtered =
        group == null ? all : all.where((LibraryEntry e) => e.groupId == group).toList();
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
            entriesOverride: asyncEntries.hasValue ? filtered : null,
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
          return EmptyState(
            icon: Icons.bookmarks_outlined,
            message: FailureCopy.emptyShelf,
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
