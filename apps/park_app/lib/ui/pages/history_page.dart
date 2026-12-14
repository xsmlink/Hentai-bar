import 'package:material_ui/material_ui.dart';
import '../../app/routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models/failure_copy.dart';
import '../../domain/models/reading_progress.dart';
import '../format/time_format.dart';
import '../tokens/tokens.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import '../widgets/reveal_in.dart';
import '../widgets/skeleton.dart';
import '../widgets/work_cover.dart';

/// 历史：按时间倒序，可清空（二次确认）。
class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key, this.embedded = false});

  /// 嵌在书架「历史」Tab 里时为 true：不画自己的 AppBar（清空按钮移到列表尾部）。
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<ReadingProgress>> asyncHistory =
        ref.watch(historyProvider);
    if (embedded) {
      return _body(context, ref, asyncHistory);
    }
    final bool hasEntries = asyncHistory.maybeWhen(
      data: (List<ReadingProgress> list) => list.isNotEmpty,
      orElse: () => false,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('历史'),
        actions: <Widget>[
          if (hasEntries)
            TextButton(
              onPressed: () => _confirmClear(context, ref),
              child: const Text('清空'),
            ),
          ParkSpacing.hGapXs,
        ],
      ),
      body: _body(context, ref, asyncHistory),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, AsyncValue<List<ReadingProgress>> asyncHistory) {
    return asyncHistory.when(
        loading: () => const DelayedSkeleton(child: ListSkeleton()),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          onRetry: () => ref.read(historyProvider.notifier).reload(),
        ),
        data: (List<ReadingProgress> entries) {
          if (entries.isEmpty) {
            return const EmptyState(
              icon: Icons.history_toggle_off_rounded,
              message: FailureCopy.emptyHistory,
            );
          }
          return ListView.separated(
            padding: ParkSpacing.page,
            itemCount: entries.length + (embedded ? 1 : 0),
            separatorBuilder: (BuildContext context, int index) =>
                ParkSpacing.gapSm,
            itemBuilder: (BuildContext context, int index) {
              if (index == entries.length) {
                return Align(
                  alignment: Alignment.center,
                  child: TextButton(
                    onPressed: () => _confirmClear(context, ref),
                    child: const Text('清空历史'),
                  ),
                );
              }
              return RevealIn(
                child: _HistoryRow(
                  progress: entries[index],
                  onOpen: () => Navigator.of(context).pushNamed(
                    ParkRoutes.work(entries[index].sourceId, entries[index].work.id),
                  ),
                ),
              );
            },
          );
        },
      );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: '清空阅读历史？',
      message: '历史清掉之后就找不回来了，收藏和阅读进度不受影响。',
      confirmLabel: '清空',
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(historyProvider.notifier).clear();
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.progress, this.onOpen});

  final ReadingProgress progress;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onOpen,
        child: Padding(
        padding: const EdgeInsets.all(ParkSpacing.md),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: ParkGrid.rowCoverWidth,
              height: ParkGrid.rowCoverHeight,
              child: WorkCover(work: progress.work, showKind: false),
            ),
            ParkSpacing.hGapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    progress.work.title,
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  ParkSpacing.gapXs,
                  Text(
                    progress.chapterTitle,
                    maxLines: ParkTextLines.single,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                  ParkSpacing.gapXs,
                  Text(
                    '已读 ${progress.percent}% · ${formatRelativeTime(progress.updatedAt)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
