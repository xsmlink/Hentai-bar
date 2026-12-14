import 'package:material_ui/material_ui.dart';

import '../../domain/models/catalog_source.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../runtime/source_diagnostics.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';

/// 「源与插件」页：可安装源目录（来自用户 index.json）+ 安装 / 卸载 +
/// 已安装源的运行时诊断（状态 / 访问过的域 / 最近错误 / 日志）。
///
/// 对应 Hentai-Park「我的 → 站点」；数据是真实索引，不是虚构种子。
class SourcesPage extends StatefulWidget {
  const SourcesPage({super.key, required this.repository, this.diagnostics});

  final CatalogRepository repository;

  /// 运行时诊断（可空：测试/离线只列目录）。
  final SourceDiagnostics? diagnostics;

  @override
  State<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends State<SourcesPage> {
  List<CatalogSource>? _sources;
  bool _loading = true;
  bool _failed = false;
  String? _busyKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final List<CatalogSource> sources = await widget.repository.all();
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _install(CatalogSource source) async {
    setState(() => _busyKey = source.key);
    try {
      await widget.repository.install(source.key);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('「${source.name}」安装失败，稍后重试')));
    }
    if (!mounted) return;
    setState(() => _busyKey = null);
    await _load();
  }

  Future<void> _uninstall(CatalogSource source) async {
    final bool ok = await showDialog<bool>(
          context: context,
          builder: (BuildContext context) => AlertDialog(
            title: Text('卸载「${source.name}」？'),
            content: const Text('脚本会被删除；这个源的 Cookie 与设置会保留，重装后还能接着用。'),
            actions: <Widget>[
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('卸载')),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;
    setState(() => _busyKey = source.key);
    await widget.repository.uninstall(source.key);
    widget.diagnostics?.clear(source.key);
    if (!mounted) return;
    setState(() => _busyKey = null);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('源与插件')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? ErrorView(onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: (_sources ?? const <CatalogSource>[]).isEmpty
                      ? ListView(children: const <Widget>[
                          EmptyState(icon: Icons.extension_outlined, message: '源目录是空的'),
                        ])
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: ParkSpacing.page,
                          itemCount: _sources!.length,
                          separatorBuilder: (BuildContext context, int index) => ParkSpacing.gapSm,
                          itemBuilder: (BuildContext context, int index) {
                            final CatalogSource s = _sources![index];
                            return _SourceTile(
                              source: s,
                              busy: _busyKey == s.key,
                              diagnostics: widget.diagnostics,
                              onInstall: () => _install(s),
                              onUninstall: () => _uninstall(s),
                            );
                          },
                        ),
                ),
    );
  }
}

/// 一条源：目录信息 +（已安装且有诊断时）运行时状态、访问过的域、最近错误、日志。
class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.source,
    required this.busy,
    required this.diagnostics,
    required this.onInstall,
    required this.onUninstall,
  });

  final CatalogSource source;
  final bool busy;
  final SourceDiagnostics? diagnostics;
  final VoidCallback onInstall;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final SourceDiagnostics? diag = diagnostics;
    if (source.installed && diag != null) {
      return ListenableBuilder(
        listenable: diag,
        builder: (BuildContext context, Widget? _) => _installedCard(context, diag),
      );
    }
    return _plainTile(context);
  }

  Widget _plainTile(BuildContext context) {
    return ListTile(
      key: ValueKey<String>('source-${source.key}'),
      leading: CircleAvatar(child: Text(source.name.characters.first)),
      title: Text(source.name),
      subtitle: Text('v${source.version}${source.installed ? ' · 已安装' : ''}'),
      trailing: busy
          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : source.installed
              ? TextButton(onPressed: onUninstall, child: const Text('卸载'))
              : FilledButton.tonal(onPressed: onInstall, child: const Text('安装')),
    );
  }

  Widget _installedCard(BuildContext context, SourceDiagnostics diag) {
    final SourceDiagnosticsEntry entry = diag.entry(source.key);
    final String status = diag.statusOf(source.key);
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (String label, Color color) = switch (status) {
      'ok' => ('运行正常', colors.primary),
      'error' => ('最近失败', colors.error),
      _ => ('已安装 · 未使用', colors.outline),
    };
    return Card(
      key: ValueKey<String>('source-${source.key}'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(ParkSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(child: Text(source.name.characters.first)),
                ParkSpacing.hGapMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(source.name, style: Theme.of(context).textTheme.titleMedium),
                      Text(
                        'v${source.version} · $label',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: onUninstall, child: const Text('卸载')),
              ],
            ),
            if (entry.hosts.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: ParkSpacing.xs),
                child: Text(
                  '访问过的域：${entry.hosts.take(4).join('、')}'
                  '${entry.hosts.length > 4 ? ' 等 ${entry.hosts.length} 个' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (entry.lastError != null)
              Padding(
                padding: EdgeInsets.only(top: ParkSpacing.xs),
                child: Text(
                  '最近错误：${entry.lastErrorCode} · ${entry.lastError}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ),
            if (entry.logs.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('日志（${entry.logs.length}）',
                    style: Theme.of(context).textTheme.bodySmall),
                children: <Widget>[
                  for (final String line in entry.logs.reversed.take(10))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(line, style: Theme.of(context).textTheme.labelSmall),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
