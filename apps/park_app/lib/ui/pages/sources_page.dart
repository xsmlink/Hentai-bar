import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/catalog_source.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../runtime/source_diagnostics.dart';
import '../../runtime/source_probe.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';

/// 「源与插件」页：可安装源目录（来自用户 index.json）+ 安装 / 卸载 +
/// 已安装源的运行时诊断（状态 / 访问过的域 / 最近错误 / 日志）。
///
/// 对应 Hentai-Park「我的 → 站点」；数据是真实索引，不是虚构种子。
class SourcesPage extends StatefulWidget {
  const SourcesPage({
    super.key,
    required this.repository,
    this.diagnostics,
    this.indexUrl = '',
    this.onSetIndex,
    this.probe,
  });

  final CatalogRepository repository;

  /// 运行时诊断（可空：测试/离线只列目录）。
  final SourceDiagnostics? diagnostics;

  /// 当前源索引地址（空 = 还没配置，App 不再自带源）。
  final String indexUrl;
  final Future<void> Function(String url)? onSetIndex;

  /// 源自检（feed → 第一条详情）；为空时不显示自检按钮。
  final SourceProbe? probe;

  @override
  State<SourcesPage> createState() => _SourcesPageState();
}

class _SourcesPageState extends State<SourcesPage> {
  List<CatalogSource>? _sources;
  bool _loading = true;
  bool _failed = false;
  String? _busyKey;
  final Map<String, SourceProbeResult> _probes = <String, SourceProbeResult>{};
  String? _probingKey;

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

  Future<void> _runProbe(CatalogSource source) async {
    final SourceProbe? probe = widget.probe;
    if (probe == null) return;
    setState(() => _probingKey = source.key);
    final SourceProbeResult result = await probe.run(source.key);
    widget.diagnostics?.log(source.key, '自检：${result.summary}');
    if (!mounted) return;
    setState(() {
      _probes[source.key] = result;
      _probingKey = null;
    });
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

  Future<void> _editIndex(BuildContext context) async {
    final TextEditingController controller =
        TextEditingController(text: widget.indexUrl);
    final String? next = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('源索引地址'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('填一个返回源清单（JSON 数组）的地址；留空 = 不加载任何源。'),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: '粘贴源清单地址'),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (next == null) return;
    await widget.onSetIndex?.call(next);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('源与插件'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('sources-index'),
            tooltip: '源索引地址',
            icon: const Icon(Icons.link),
            onPressed: () => _editIndex(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? ErrorView(onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: (_sources ?? const <CatalogSource>[]).isEmpty
                      ? ListView(
                          children: <Widget>[
                            EmptyState(
                              icon: Icons.extension_outlined,
                              message: widget.indexUrl.isEmpty
                                  ? '还没有源索引。填一个索引地址，就能自己挑源安装。'
                                  : '索引里暂时没有源，检查地址或稍后重试。',
                            ),
                            Center(
                              child: FilledButton.tonal(
                                key: const ValueKey<String>('sources-add-index'),
                                onPressed: () => _editIndex(context),
                                child: Text(widget.indexUrl.isEmpty ? '添加源索引' : '修改索引地址'),
                              ),
                            ),
                          ],
                        )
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
                              probe: widget.probe,
                              probeResult: _probes[s.key],
                              probing: _probingKey == s.key,
                              onProbe: () => _runProbe(s),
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
    required this.probe,
    required this.probeResult,
    required this.probing,
    required this.onProbe,
    required this.onInstall,
    required this.onUninstall,
  });

  final CatalogSource source;
  final bool busy;
  final SourceDiagnostics? diagnostics;
  final SourceProbe? probe;
  final SourceProbeResult? probeResult;
  final bool probing;
  final VoidCallback onProbe;
  final VoidCallback onInstall;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    final SourceDiagnostics? diag = diagnostics;
    // 有诊断或有自检能力时都用卡片形态（自检按钮在卡片里）
    if (source.installed && (diag != null || probe != null)) {
      if (diag == null) return _installedCard(context, null);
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

  Future<void> _copyDiagnostics(BuildContext context) async {
    final StringBuffer buf = StringBuffer()
      ..writeln('源：${source.name}（${source.key}）v${source.version}')
      ..writeln('索引：${source.scriptUrl}')
      ..writeln('探测：${probeResult?.summary ?? '未自检'}');
    final SourceDiagnosticsEntry? e = diagnostics?.entry(source.key);
    if (e != null) {
      if (e.hosts.isNotEmpty) buf.writeln('访问域：${e.hosts.join(', ')}');
      if (e.lastError != null) buf.writeln('最近错误：${e.lastErrorCode} · ${e.lastError}');
      if (e.logs.isNotEmpty) {
        buf.writeln('日志（最近 10 条）：');
        for (final String line in e.logs.reversed.take(10)) {
          buf.writeln('  $line');
        }
      }
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('诊断已复制，直接粘给我就行')));
  }

  Widget _installedCard(BuildContext context, SourceDiagnostics? diag) {
    final SourceDiagnosticsEntry? entry = diag?.entry(source.key);
    final String status = diag?.statusOf(source.key) ?? 'idle';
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
                if (probe != null)
                  TextButton(
                    key: ValueKey<String>('source-probe-${source.key}'),
                    onPressed: probing ? null : onProbe,
                    child: Text(probing ? '自检中…' : '自检'),
                  ),
                IconButton(
                  key: ValueKey<String>('source-copy-${source.key}'),
                  tooltip: '复制诊断',
                  icon: const Icon(Icons.copy_all_outlined, size: ParkIconSize.sm),
                  onPressed: () => _copyDiagnostics(context),
                ),
                TextButton(onPressed: onUninstall, child: const Text('卸载')),
              ],
            ),
            if (probeResult != null)
              Padding(
                padding: EdgeInsets.only(top: ParkSpacing.xs),
                child: Text(
                  probeResult!.summary,
                  key: ValueKey<String>('source-probe-result-${source.key}'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: probeResult!.ok
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.error,
                      ),
                ),
              ),
            if (entry != null && entry.hosts.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(top: ParkSpacing.xs),
                child: Text(
                  '访问过的域：${entry.hosts.take(4).join('、')}'
                  '${entry.hosts.length > 4 ? ' 等 ${entry.hosts.length} 个' : ''}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (entry?.lastError != null)
              Padding(
                padding: EdgeInsets.only(top: ParkSpacing.xs),
                child: Text(
                  '最近错误：${entry!.lastErrorCode} · ${entry.lastError}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.error),
                ),
              ),
            if (entry != null && entry.logs.isNotEmpty)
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
