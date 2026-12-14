import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import 'history_page.dart';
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
      length: 3,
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
              Tab(text: '最近阅读'),
              Tab(text: '历史'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            _ShelfTab(
              asyncEntries: ref.watch(favoritesProvider),
              layout: layout,
              onRetry: () => ref.invalidate(favoritesProvider),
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

class _ShelfTab extends ConsumerWidget {
  const _ShelfTab({
    required this.asyncEntries,
    required this.layout,
    required this.onRetry,
  });

  final AsyncValue<List<LibraryEntry>> asyncEntries;
  final ShelfLayout layout;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return asyncEntries.when(
      loading: () => const DelayedSkeleton(child: GridSkeleton()),
      error: (Object error, StackTrace stackTrace) =>
          ErrorView(onRetry: onRetry),
      data: (List<LibraryEntry> entries) {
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
              ? _EntryGrid(entries: entries)
              : _EntryList(entries: entries),
        );
      },
    );
  }
}

class _EntryGrid extends ConsumerWidget {
  const _EntryGrid({required this.entries});

  final List<LibraryEntry> entries;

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
        return RevealIn(
          child: WorkGridCard(
            entry: entry,
            onOpen: () => _openDetail(context, entry),
            onToggleFavorite: () => _toggleFavorite(context, ref, entry),
          ),
        );
      },
    );
  }
}

class _EntryList extends ConsumerWidget {
  const _EntryList({required this.entries});

  final List<LibraryEntry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      padding: ParkSpacing.page,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: entries.length,
      separatorBuilder: (BuildContext context, int index) => ParkSpacing.gapSm,
      itemBuilder: (BuildContext context, int index) {
        final LibraryEntry entry = entries[index];
        return RevealIn(
          child: WorkListRow(
            entry: entry,
            onOpen: () => _openDetail(context, entry),
            onToggleFavorite: () => _toggleFavorite(context, ref, entry),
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
