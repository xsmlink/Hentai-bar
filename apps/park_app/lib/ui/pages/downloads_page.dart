import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models/download_task.dart';
import '../../domain/models/failure_copy.dart';
import '../format/time_format.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import '../widgets/reveal_in.dart';
import '../widgets/section_panel.dart';
import '../widgets/skeleton.dart';
import '../widgets/work_cover.dart';

/// 下载：进行中 / 已完成 / 失败三段，暂停、重试、清理（`SPEC.md` 第 10 章第 8 页）。
class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<DownloadTask>> asyncTasks =
        ref.watch(downloadsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('下载'),
        actions: <Widget>[
          TextButton(
            onPressed: () =>
                ref.read(downloadsProvider.notifier).startFromRecent(),
            child: const Text('发起下载'),
          ),
          ParkSpacing.hGapXs,
        ],
      ),
      body: asyncTasks.when(
        loading: () => const DelayedSkeleton(child: ListSkeleton()),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          onRetry: () => ref.invalidate(downloadsProvider),
        ),
        data: (List<DownloadTask> tasks) => _DownloadsBody(tasks: tasks),
      ),
    );
  }
}

class _DownloadsBody extends ConsumerWidget {
  const _DownloadsBody({required this.tasks});

  final List<DownloadTask> tasks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DownloadsController controller = ref.read(downloadsProvider.notifier);
    final List<DownloadTask> active = tasks
        .where((DownloadTask t) => t.stage.isActive)
        .toList(growable: false);
    final List<DownloadTask> completed = tasks
        .where((DownloadTask t) => t.stage == DownloadStage.completed)
        .toList(growable: false);
    final List<DownloadTask> failed = tasks
        .where((DownloadTask t) => t.stage == DownloadStage.failed)
        .toList(growable: false);

    if (tasks.isEmpty) {
      return EmptyState(
        icon: Icons.download_outlined,
        message: FailureCopy.emptyDownloads,
        actionLabel: '发起下载',
        onAction: controller.startFromRecent,
      );
    }

    return ListView(
      padding: ParkSpacing.page,
      children: <Widget>[
        if (active.isNotEmpty)
          RevealIn(
            child: SectionPanel(
              title: '进行中 · ${active.length}',
              children: <Widget>[
                for (final DownloadTask task in active)
                  _ActiveRow(
                    task: task,
                    onPause: () => controller.pause(task.id),
                    onResume: () => controller.resume(task.id),
                  ),
              ],
            ),
          ),
        if (active.isNotEmpty && completed.isNotEmpty) ParkSpacing.gapMd,
        if (completed.isNotEmpty)
          RevealIn(
            child: SectionPanel(
              title: '已完成 · ${completed.length}',
              action: TextButton(
                onPressed: controller.clearCompleted,
                child: const Text('清理'),
              ),
              children: <Widget>[
                for (final DownloadTask task in completed)
                  _DoneRow(task: task),
              ],
            ),
          ),
        if (completed.isNotEmpty && failed.isNotEmpty) ParkSpacing.gapMd,
        if (failed.isNotEmpty)
          RevealIn(
            child: SectionPanel(
              title: '失败 · ${failed.length}',
              action: TextButton(
                onPressed: controller.clearFailed,
                child: const Text('清理'),
              ),
              children: <Widget>[
                for (final DownloadTask task in failed)
                  _FailedRow(
                    task: task,
                    onRetry: () => controller.retry(task.id),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TaskHeader extends StatelessWidget {
  const _TaskHeader({required this.task, this.trailing});

  final DownloadTask task;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: <Widget>[
        SizedBox(
          width: ParkGrid.rowCoverWidth,
          height: ParkGrid.rowCoverHeight,
          child: WorkCover(work: task.work, showKind: false),
        ),
        ParkSpacing.hGapMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                task.work.title,
                maxLines: ParkTextLines.single,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              ParkSpacing.gapXs,
              Text(
                task.chapterLabel,
                maxLines: ParkTextLines.single,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        if (trailing != null) ...<Widget>[ParkSpacing.hGapSm, trailing!],
      ],
    );
  }
}

class _ActiveRow extends StatelessWidget {
  const _ActiveRow({
    required this.task,
    required this.onPause,
    required this.onResume,
  });

  final DownloadTask task;
  final VoidCallback onPause;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool paused = task.stage == DownloadStage.paused;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ParkSpacing.xs),
      child: Column(
        children: <Widget>[
          _TaskHeader(
            task: task,
            trailing: IconButton(
              tooltip: paused ? '继续' : '暂停',
              onPressed: paused ? onResume : onPause,
              icon: Icon(
                paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              ),
            ),
          ),
          ParkSpacing.gapSm,
          ClipRRect(
            borderRadius: ParkRadius.pillBorder,
            child: LinearProgressIndicator(value: task.progress),
          ),
          ParkSpacing.gapXs,
          Row(
            children: <Widget>[
              Text(
                paused ? '已暂停' : '下载中',
                style: theme.textTheme.bodySmall,
              ),
              const Spacer(),
              Text('${task.percent}%', style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ParkSpacing.xs),
      child: _TaskHeader(
        task: task,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              task.createdAt == null
                  ? '已完成'
                  : formatRelativeTime(task.createdAt!),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            ParkSpacing.hGapXs,
            Icon(
              Icons.check_circle_outline,
              size: ParkIconSize.md,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _FailedRow extends StatelessWidget {
  const _FailedRow({required this.task, required this.onRetry});

  final DownloadTask task;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ParkSpacing.xs),
      child: Column(
        children: <Widget>[
          _TaskHeader(
            task: task,
            trailing: TextButton(
              onPressed: onRetry,
              child: const Text('重试'),
            ),
          ),
          ParkSpacing.gapXs,
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              task.hintOrGeneric,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
