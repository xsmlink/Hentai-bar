import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/models/app_settings.dart';
import '../tokens/tokens.dart';

/// 「我的」里的二级页。已有后端支撑的做成开关；还没做的照实写「未接入」，
/// 不摆一堆点了没反应的假开关。
class ProfileDetailPage extends ConsumerWidget {
  const ProfileDetailPage({super.key, required this.slug});

  /// video / library / search / privacy / notifications / filter
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppSettings settings =
        ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final (String title, List<Widget> rows) = switch (slug) {
      'video' => (
          '短视频',
          <Widget>[
            _Info('预加载：2 条（未接入，播放器接入后生效）'),
            _Info('保留已看：2 条（未接入）'),
            _Info('说明：短视频源需要 selection 片段，当前播放器只吃整集流。'),
          ],
        ),
      'library' => (
          '收藏与下载',
          <Widget>[
            _Toggle(
              label: '自动检查更新',
              description: '打开后开 App 时检查订阅新章（当前仅在「订阅」页手动检查）',
              value: settings.autoCheckUpdates,
              onChanged: (bool v) =>
                  ref.read(settingsProvider.notifier).apply((AppSettings s) => s.copyWith(autoCheckUpdates: v)),
            ),
            _Info('下载：队列已实现，真实传输（Range 断点续传）已就绪但未接线。'),
          ],
        ),
      'search' => (
          '搜索与翻译',
          <Widget>[
            _Info('聚合搜索：已接真实源，按源分组。'),
            _Info('内容翻译：未接入（需要翻译服务与逐页缓存）。'),
          ],
        ),
      'privacy' => (
          '隐私与安全',
          <Widget>[
            _Toggle(
              label: '无痕模式',
              description: '暂停记录历史、阅读进度与已读状态',
              value: settings.incognito,
              onChanged: (bool v) =>
                  ref.read(settingsProvider.notifier).apply((AppSettings s) => s.copyWith(incognito: v)),
            ),
            _Info('应用锁 / 后台模糊：未接入。'),
          ],
        ),
      'notifications' => (
          '订阅与通知',
          <Widget>[
            _Toggle(
              label: '自动检查',
              description: '打开后开 App 时检查一次订阅更新',
              value: settings.autoCheckUpdates,
              onChanged: (bool v) =>
                  ref.read(settingsProvider.notifier).apply((AppSettings s) => s.copyWith(autoCheckUpdates: v)),
            ),
            _Action(
              label: '立即检查一次',
              onTap: () async {
                final int n = await ref.read(subscriptionsProvider.notifier).checkUpdates();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text('检查完成：$n 部有新章')));
              },
            ),
            _Info('系统通知：未接入（需要通知权限与后台任务）。'),
          ],
        ),
      'filter' => (
          '内容过滤',
          <Widget>[
            _Info('标签屏蔽：未接入。'),
            _Info('当前可用的筛选在收藏页顶部（域 / 站点 / 分类）。'),
          ],
        ),
      _ => ('设置', <Widget>[_Info('这个入口还没有内容。')]),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: ParkSpacing.page,
        children: <Widget>[
          for (final Widget row in rows) ...<Widget>[row, ParkSpacing.gapSm],
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: ParkSpacing.md, vertical: ParkSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: Theme.of(context).textTheme.titleMedium),
                  Text(description, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.label, required this.onTap});

  final String label;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(onPressed: onTap, child: Text(label)),
    );
  }
}
