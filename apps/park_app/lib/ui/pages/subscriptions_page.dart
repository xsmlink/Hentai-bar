import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/subscription.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';
import '../widgets/work_cover.dart';

/// 订阅（追更）页：关注的作品 + 是否有新章 + 手动检查更新。
///
/// 对应 Hentai-Park「收藏 → 更新」；检查更新用内容会话逐个拉详情比对章节数，
/// 单源失败只跳过该条（错误记录在源诊断里）。
class SubscriptionsPage extends ConsumerWidget {
  const SubscriptionsPage({super.key, this.onOpenWork});

  final void Function(Subscription subscription)? onOpenWork;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Subscription>> async = ref.watch(subscriptionsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (Object error, StackTrace stackTrace) => ErrorView(
        onRetry: () => ref.invalidate(subscriptionsProvider),
      ),
      data: (List<Subscription> subs) {
        if (subs.isEmpty) {
          return const EmptyState(
            icon: Icons.notifications_none,
            message: '还没有订阅。在作品详情里关注后，新章会在这里提示。',
          );
        }
        final int updates = subs.where((Subscription s) => s.hasUpdate).length;
        return RefreshIndicator(
          onRefresh: () async {
            await ref.read(subscriptionsProvider.notifier).checkUpdates();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: ParkSpacing.page,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      updates > 0 ? '$updates 部有新章' : '共 ${subs.length} 部订阅',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton.icon(
                    key: const ValueKey<String>('check-updates'),
                    onPressed: () async {
                      final int n =
                          await ref.read(subscriptionsProvider.notifier).checkUpdates();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text('检查完成：$n 部有新章')));
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('检查更新'),
                  ),
                ],
              ),
              ParkSpacing.gapSm,
              for (final Subscription s in subs)
                Card(
                  margin: EdgeInsets.only(bottom: ParkSpacing.sm),
                  child: InkWell(
                    onTap: onOpenWork == null ? null : () => onOpenWork!(s),
                    child: Padding(
                      padding: EdgeInsets.all(ParkSpacing.md),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: ParkGrid.rowCoverWidth,
                            height: ParkGrid.rowCoverHeight,
                            child: WorkCover(work: s.work, showKind: false),
                          ),
                          ParkSpacing.hGapMd,
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(s.work.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.titleMedium),
                                ParkSpacing.gapXs,
                                Text(
                                  s.hasUpdate
                                      ? '有新章 · ${s.latestTitle ?? ''}'
                                      : '已是最新 · 共 ${s.chapterCount} 章',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: s.hasUpdate
                                            ? Theme.of(context).colorScheme.primary
                                            : null,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: '取消订阅',
                            icon: const Icon(Icons.notifications_off_outlined),
                            onPressed: () =>
                                ref.read(subscriptionsProvider.notifier).unfollow(s.key),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
