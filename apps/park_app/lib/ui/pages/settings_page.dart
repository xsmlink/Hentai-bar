import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/failure_copy.dart';
import '../format/time_format.dart';
import '../../app/build_info.dart';
import '../../app/routes.dart';
import '../tokens/tokens.dart';
import '../widgets/error_view.dart';
import '../widgets/section_panel.dart';
import '../widgets/skeleton.dart';

/// 设置页里可以深链的分组（路由参数 `/settings/<slug>`）。
enum SettingsSection {
  appearance('appearance', '外观'),
  reading('reading', '阅读'),
  network('network', '网络'),
  storage('storage', '存储'),
  backup('backup', '备份与恢复'),
  about('about', '关于');

  const SettingsSection(this.slug, this.label);

  final String slug;
  final String label;

  static SettingsSection? bySlug(String slug) {
    for (final SettingsSection section in SettingsSection.values) {
      if (section.slug == slug) return section;
    }
    return null;
  }
}

/// 设置：外观 / 阅读 / 网络 / 存储 / 备份与恢复 / 关于。
///
/// 每一项都写回 `SettingsRepository`（P3 是内存实现，接口即 drift 适配点）。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key, this.initialSection});

  final SettingsSection? initialSection;

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final Map<SettingsSection, GlobalKey> _anchors =
      <SettingsSection, GlobalKey>{
    for (final SettingsSection section in SettingsSection.values)
      section: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    final SettingsSection? section = widget.initialSection;
    if (section != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final BuildContext? target = _anchors[section]?.currentContext;
        if (target == null) return;
        Scrollable.ensureVisible(
          target,
          duration: ParkMotion.page,
          curve: ParkMotion.pageCurve,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<AppSettings> asyncSettings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: asyncSettings.when(
        loading: () => const DelayedSkeleton(child: ListSkeleton(count: 4)),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          onRetry: () => ref.invalidate(settingsProvider),
        ),
        data: (AppSettings settings) => ListView(
          padding: ParkSpacing.page,
          children: <Widget>[
            _section(
              SettingsSection.appearance,
              _appearance(context, settings),
            ),
            ParkSpacing.gapMd,
            _section(SettingsSection.reading, _reading(context, settings)),
            ParkSpacing.gapMd,
            _section(SettingsSection.network, _network(context, ref, settings)),
            ParkSpacing.gapMd,
            _section(SettingsSection.storage, _storage(context, ref)),
            ParkSpacing.gapMd,
            _section(SettingsSection.backup, _backup(context, ref)),
            ParkSpacing.gapMd,
            _section(SettingsSection.about, _about(context)),
            ParkSpacing.gapXl,
          ],
        ),
      ),
    );
  }

  Widget _section(SettingsSection section, List<Widget> children) {
    return KeyedSubtree(
      key: _anchors[section],
      child: SectionPanel(title: section.label, children: children),
    );
  }

  // ------------------------------------------------------------ 外观
  List<Widget> _appearance(BuildContext context, AppSettings settings) {
    return <Widget>[
      SettingRow(
        label: '主题',
        trailing: SegmentedButton<AppearanceMode>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<AppearanceMode>>[
            ButtonSegment<AppearanceMode>(
              value: AppearanceMode.dark,
              label: Text('深色'),
            ),
            ButtonSegment<AppearanceMode>(
              value: AppearanceMode.light,
              label: Text('浅色'),
            ),
            ButtonSegment<AppearanceMode>(
              value: AppearanceMode.system,
              label: Text('系统'),
            ),
          ],
          selected: <AppearanceMode>{settings.appearance},
          onSelectionChanged: (Set<AppearanceMode> selection) => _apply(
            context,
            (AppSettings s) => s.copyWith(appearance: selection.first),
          ),
        ),
      ),
      SettingRow(
        label: '强调色',
        description: ParkAccents.of(settings.accent).label,
      ),
      _AccentPicker(
        selected: settings.accent,
        onSelected: (AccentId id) => _apply(
          context,
          (AppSettings s) => s.copyWith(accent: id),
        ),
      ),
      SettingRow(
        label: '字号',
        trailing: SegmentedButton<FontSizePreset>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<FontSizePreset>>[
            ButtonSegment<FontSizePreset>(
              value: FontSizePreset.small,
              label: Text('小'),
            ),
            ButtonSegment<FontSizePreset>(
              value: FontSizePreset.standard,
              label: Text('标准'),
            ),
            ButtonSegment<FontSizePreset>(
              value: FontSizePreset.large,
              label: Text('大'),
            ),
          ],
          selected: <FontSizePreset>{settings.fontSize},
          onSelectionChanged: (Set<FontSizePreset> selection) => _apply(
            context,
            (AppSettings s) => s.copyWith(fontSize: selection.first),
          ),
        ),
      ),
      SettingRow(
        label: '密度',
        trailing: SegmentedButton<DensityLevel>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<DensityLevel>>[
            ButtonSegment<DensityLevel>(
              value: DensityLevel.compact,
              label: Text('紧凑'),
            ),
            ButtonSegment<DensityLevel>(
              value: DensityLevel.standard,
              label: Text('标准'),
            ),
            ButtonSegment<DensityLevel>(
              value: DensityLevel.comfortable,
              label: Text('宽松'),
            ),
          ],
          selected: <DensityLevel>{settings.density},
          onSelectionChanged: (Set<DensityLevel> selection) => _apply(
            context,
            (AppSettings s) => s.copyWith(density: selection.first),
          ),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 阅读
  List<Widget> _reading(BuildContext context, AppSettings settings) {
    return <Widget>[
      SettingRow(
        label: '默认翻页',
        trailing: SegmentedButton<PageTurnMode>(
          showSelectedIcon: false,
          segments: const <ButtonSegment<PageTurnMode>>[
            ButtonSegment<PageTurnMode>(
              value: PageTurnMode.scroll,
              label: Text('滚动'),
            ),
            ButtonSegment<PageTurnMode>(
              value: PageTurnMode.slide,
              label: Text('翻页'),
            ),
            ButtonSegment<PageTurnMode>(
              value: PageTurnMode.fade,
              label: Text('淡入'),
            ),
          ],
          selected: <PageTurnMode>{settings.pageTurn},
          onSelectionChanged: (Set<PageTurnMode> selection) => _apply(
            context,
            (AppSettings s) => s.copyWith(pageTurn: selection.first),
          ),
        ),
      ),
      SettingRow(
        label: '裁白边',
        description: '漫画默认裁掉图片四周的空白',
        trailing: Switch(
          value: settings.cropMargins,
          onChanged: (bool value) => _apply(
            context,
            (AppSettings s) => s.copyWith(cropMargins: value),
          ),
        ),
      ),
      SettingRow(
        label: '行高',
        description: '阅读器正文行高 ${kReaderLineHeightMin.toStringAsFixed(1)}'
            ' – ${kReaderLineHeightMax.toStringAsFixed(1)}',
        trailing: Text(
          settings.readerLineHeight.toStringAsFixed(1),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      Slider(
        value: settings.readerLineHeight,
        min: kReaderLineHeightMin,
        max: kReaderLineHeightMax,
        divisions: 4,
        label: settings.readerLineHeight.toStringAsFixed(1),
        onChanged: (double value) => _apply(
          context,
          (AppSettings s) => s.copyWith(readerLineHeight: value),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 网络
  List<Widget> _network(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) {
    return <Widget>[
      SettingRow(
        label: '并发',
        description: '同时进行的请求数',
        trailing: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: <ButtonSegment<int>>[
            for (final int value in kConcurrencyChoices)
              ButtonSegment<int>(value: value, label: Text('$value')),
          ],
          selected: <int>{settings.concurrency},
          onSelectionChanged: (Set<int> selection) => _apply(
            context,
            (AppSettings s) => s.copyWith(concurrency: selection.first),
          ),
        ),
      ),
      SettingRow(
        label: '缓存上限',
        description: '媒体缓存超过上限后按最近最少使用淘汰',
        trailing: DropdownButton<int>(
          value: settings.cacheLimitMb,
          underline: const SizedBox.shrink(),
          items: <DropdownMenuItem<int>>[
            for (final int value in kCacheLimitChoicesMb)
              DropdownMenuItem<int>(value: value, child: Text('$value MB')),
          ],
          onChanged: (int? value) {
            if (value == null) return;
            _apply(context, (AppSettings s) => s.copyWith(cacheLimitMb: value));
          },
        ),
      ),
      SettingRow(
        label: '仅 Wi-Fi 下载',
        description: '移动网络下暂停所有下载',
        trailing: Switch(
          value: settings.wifiOnlyDownloads,
          onChanged: (bool value) => _apply(
            context,
            (AppSettings s) => s.copyWith(wifiOnlyDownloads: value),
          ),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 存储
  List<Widget> _storage(BuildContext context, WidgetRef ref) {
    return <Widget>[
      SettingRow(
        label: '清理缓存',
        description: '清掉图片 / 章节缓存，收藏与进度不受影响',
        trailing: TextButton(
          onPressed: () => _clearCache(context, ref),
          child: const Text('清理'),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 备份与恢复
  List<Widget> _backup(BuildContext context, WidgetRef ref) {
    final AsyncValue<DateTime?> asyncBackup =
        ref.watch(lastBackupAtProvider);
    final String lastText = asyncBackup.maybeWhen(
      data: (DateTime? at) => at == null ? '还没有备份' : '上次备份 ${formatRelativeTime(at)}',
      orElse: () => '正在读取备份记录…',
    );
    final String? path = ref.read(settingsRepositoryProvider).backupPath;
    return <Widget>[
      SettingRow(
        label: '备份位置',
        description: path ?? '内存模式（重装前请先导出到文件）',
      ),
      SettingRow(
        label: '导出备份',
        description: lastText,
        trailing: FilledButton.tonal(
          onPressed: () => _createBackup(context, ref),
          child: const Text('导出备份'),
        ),
      ),
      SettingRow(
        label: '从文件恢复',
        description: '选一个之前导出的备份文件（.json）',
        trailing: OutlinedButton(
          key: const ValueKey<String>('settings-restore-file'),
          onPressed: () => _restoreFromFile(context, ref),
          child: const Text('选择文件'),
        ),
      ),
      SettingRow(
        label: '从备份恢复',
        description: '用最近一次备份覆盖当前设置',
        trailing: OutlinedButton(
          onPressed: () => _restoreBackup(context, ref),
          child: const Text('恢复'),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 关于
  List<Widget> _about(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return <Widget>[
      SettingRow(
        label: '源与插件',
        description: '安装/卸载源，查看运行日志与访问过的域',
        trailing: TextButton(
          key: const ValueKey<String>('settings-sources'),
          onPressed: () => Navigator.of(context).pushNamed(ParkRoutes.sources),
          child: const Text('管理'),
        ),
      ),
      SettingRow(label: '应用版本', trailing: Text(kParkVersion, style: theme.textTheme.bodyMedium)),
      SettingRow(label: '源插件协议', trailing: Text('v1（冻结）', style: theme.textTheme.bodyMedium)),
      SettingRow(
        label: '开源许可',
        trailing: TextButton(
          onPressed: () => showLicensePage(
            context: context,
            applicationName: 'Park',
            applicationVersion: '1.0.0',
          ),
          child: const Text('查看'),
        ),
      ),
    ];
  }

  // ------------------------------------------------------------ 动作
  Future<void> _apply(
    BuildContext context,
    AppSettings Function(AppSettings current) transform,
  ) async {
    try {
      await ref.read(settingsProvider.notifier).apply(transform);
    } catch (_) {
      if (!context.mounted) return;
      _notify(context, FailureCopy.settingsFailed);
    }
  }

  Future<void> _clearCache(BuildContext context, WidgetRef ref) async {
    try {
      final int freed = await ref.read(settingsProvider.notifier).clearCache();
      if (!context.mounted) return;
      _notify(context, '已释放 ${formatBytes(freed)} 缓存');
    } catch (_) {
      if (!context.mounted) return;
      _notify(context, FailureCopy.cacheFailed);
    }
  }

  Future<void> _createBackup(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(settingsProvider.notifier).createBackup();
      ref.invalidate(lastBackupAtProvider);
      if (!context.mounted) return;
      _notify(context, '备份已生成');
    } catch (_) {
      if (!context.mounted) return;
      _notify(context, FailureCopy.backupFailed);
    }
  }

  Future<void> _restoreFromFile(BuildContext context, WidgetRef ref) async {
    try {
      final List<PlatformFile> picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: <String>['json'],
      );
      final String? path = picked.isEmpty ? null : picked.first.path;
      if (path == null || !context.mounted) return;
      await ref.read(settingsRepositoryProvider).restoreBackupFromFile(path);
      ref.invalidate(lastBackupAtProvider);
      if (!context.mounted) return;
      _notify(context, '已从文件恢复');
    } catch (_) {
      if (!context.mounted) return;
      _notify(context, FailureCopy.backupFailed);
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final bool ok = await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: const Text('从备份恢复？'),
            content: const Text('会用最近一次备份覆盖当前设置。收藏、进度等数据按备份内容合并，不会删掉备份里没有的条目。'),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('恢复')),
            ],
          ),
        ) ??
        false;
    if (!ok || !context.mounted) return;
    try {
      await ref.read(settingsProvider.notifier).restoreBackup();
      ref.invalidate(lastBackupAtProvider);
      if (!context.mounted) return;
      _notify(context, '已从备份恢复');
    } catch (_) {
      if (!context.mounted) return;
      _notify(context, FailureCopy.backupFailed);
    }
  }

  void _notify(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// 6 套强调色的选择器（色块 + 选中描边，色值来自 Token）。
class _AccentPicker extends StatelessWidget {
  const _AccentPicker({required this.selected, required this.onSelected});

  final AccentId selected;
  final ValueChanged<AccentId> onSelected;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: ParkSpacing.sm,
      runSpacing: ParkSpacing.sm,
      children: <Widget>[
        for (final AccentPreset preset in ParkAccents.all)
          Tooltip(
            message: preset.label,
            child: InkWell(
              borderRadius: ParkRadius.pillBorder,
              onTap: () => onSelected(preset.id),
              child: Container(
                width: ParkSpacing.xl,
                height: ParkSpacing.xl,
                decoration: BoxDecoration(
                  color: preset.seed,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: preset.id == selected
                        ? scheme.onSurface
                        : scheme.outlineVariant,
                    width: preset.id == selected
                        ? ParkLayers.hairline * 2
                        : ParkLayers.hairline,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
