import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/routes.dart';
import '../../domain/models/app_settings.dart';
import '../format/time_format.dart';
import '../tokens/tokens.dart';
import 'settings_page.dart';

/// 「我的」落地页：按 HentaiPark 的形态——顶部无痕开关 + 三组入口行。
///
/// 每行是一个入口，点进去是各自的小页（外观/阅读/网络/存储/备份/站点…）；
/// 没有后端支撑的（短视频预载、搜索翻译、内容过滤）明确标「未接入」，不装作能用。
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AppSettings> async = ref.watch(settingsProvider);
    final AppSettings settings = async.valueOrNull ?? const AppSettings();
    final List<String> groups = ref.watch(groupsProvider).valueOrNull ?? const <String>[];
    final int installed = ref.watch(installedSourcesProvider).valueOrNull?.length ?? 0;
    final DateTime? backupAt = ref.watch(lastBackupAtProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的'),
        titleTextStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
      body: ListView(
        padding: ParkSpacing.page,
        children: <Widget>[
          _Card(<Widget>[
            _SwitchRow(
              key: const ValueKey<String>('profile-incognito'),
              icon: Icons.visibility_off_outlined,
              title: '无痕模式',
              subtitle: '暂停记录历史、阅读进度与已读状态',
              value: settings.incognito,
              onChanged: (bool v) => _apply(context, ref, (AppSettings s) => s.copyWith(incognito: v)),
            ),
          ]),
          _GroupLabel('使用'),
          _Card(<Widget>[
            _NavRow(
              icon: Icons.palette_outlined,
              title: '外观',
              subtitle: settings.appearance == AppearanceMode.dark
                  ? '深色 · 跟随系统'
                  : settings.appearance == AppearanceMode.light
                      ? '浅色 · 跟随系统'
                      : '跟随系统',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.appearance)),
            ),
            _NavRow(
              key: const ValueKey<String>('profile-reading'),
              icon: Icons.menu_book_outlined,
              title: '阅读',
              subtitle: '上下滚动（条漫）',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.reading)),
            ),
            _NavRow(
              icon: Icons.play_circle_outline,
              title: '短视频',
              subtitle: '预加载 2 条，保留已看 2 条',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('video')),
            ),
            _NavRow(
              icon: Icons.download_outlined,
              title: '收藏与下载',
              subtitle: settings.autoCheckUpdates ? '自动检查更新' : '不自动检查更新',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('library')),
            ),
            _NavRow(
              icon: Icons.translate,
              title: '搜索与翻译',
              subtitle: '多语言搜索、内容翻译',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('search')),
            ),
          ]),
          _GroupLabel('连接与隐私'),
          _Card(<Widget>[
            _NavRow(
              icon: Icons.public,
              title: '网络',
              subtitle: '代理 · 超时 · 并发',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.network)),
            ),
            _NavRow(
              icon: Icons.lock_outline,
              title: '隐私与安全',
              subtitle: settings.incognito ? '无痕模式已开启' : '无痕模式已关闭',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('privacy')),
            ),
            _NavRow(
              icon: Icons.notifications_none,
              title: '订阅与通知',
              subtitle: settings.autoCheckUpdates ? '自动检查' : '仅手动检查',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('notifications')),
            ),
            _NavRow(
              icon: Icons.block,
              title: '内容过滤',
              subtitle: groups.isEmpty ? '未屏蔽标签' : '分组 ${groups.length} 个',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.profileDetail('filter')),
            ),
          ]),
          _GroupLabel('数据'),
          _Card(<Widget>[
            _NavRow(
              icon: Icons.hub_outlined,
              title: '站点',
              subtitle: installed == 0 ? '还没有启用站点' : '$installed 个站点已启用',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.sources),
            ),
            _NavRow(
              icon: Icons.pie_chart_outline,
              title: '存储',
              subtitle: '缓存、下载、数据库占用与清理',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.storage)),
            ),
            _NavRow(
              icon: Icons.history,
              title: '备份',
              subtitle: backupAt == null ? '还没有备份' : '上次备份 ${formatRelativeTime(backupAt)}',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.backup)),
            ),
            _NavRow(
              icon: Icons.info_outline,
              title: '关于',
              subtitle: '版本、更新、许可证与日志',
              onTap: () => Navigator.of(context).pushNamed(ParkRoutes.settingsSection(SettingsSection.about)),
            ),
          ]),
          ParkSpacing.gapLg,
        ],
      ),
    );
  }

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    AppSettings Function(AppSettings current) transform,
  ) async {
    try {
      await ref.read(settingsProvider.notifier).apply(transform);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('设置没保存成功，稍后再试')));
    }
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: ParkSpacing.xs, top: ParkSpacing.lg, bottom: ParkSpacing.xs),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: ParkRadius.panelBorder,
        border: Border.fromBorderSide(
          BorderSide(color: colors.outlineVariant, width: ParkLayers.hairline),
        ),
      ),
      child: Column(children: children),
    );
  }
}

/// 圆角小方块图标（HentaiPark 每个入口左侧那一枚）。
class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(ParkRadius.button),
      ),
      child: Icon(icon, size: ParkIconSize.md, color: colors.onSurfaceVariant),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: ParkSpacing.md, vertical: ParkSpacing.sm),
        child: Row(
          children: <Widget>[
            _RowIcon(icon),
            ParkSpacing.hGapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: ParkIconSize.md,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: ParkSpacing.md, vertical: ParkSpacing.sm),
      child: Row(
        children: <Widget>[
          _RowIcon(icon),
          ParkSpacing.hGapMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
