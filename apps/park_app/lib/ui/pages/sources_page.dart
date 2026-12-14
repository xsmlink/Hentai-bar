import 'package:material_ui/material_ui.dart';

import '../../domain/models/catalog_source.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../tokens/tokens.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_view.dart';

/// 「源与插件」页：可安装源目录（来自用户 index.json）+ 安装 / 启停 / 卸载。
///
/// 对应 Hentai-Park「我的 → 站点」；数据是真实索引，不再是虚构种子。
class SourcesPage extends StatefulWidget {
  const SourcesPage({super.key, required this.repository});

  final CatalogRepository repository;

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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('「${source.name}」安装失败，稍后重试')));
    }
    if (!mounted) return;
    setState(() => _busyKey = null);
    await _load();
  }

  Future<void> _uninstall(CatalogSource source) async {
    setState(() => _busyKey = source.key);
    await widget.repository.uninstall(source.key);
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
                  child: _sources == null || _sources!.isEmpty
                      ? ListView(children: const <Widget>[EmptyState(icon: Icons.extension_outlined, message: '源目录是空的')])
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: ParkSpacing.page,
                          itemCount: _sources!.length,
                          separatorBuilder: (BuildContext context, int index) => ParkSpacing.gapXs,
                          itemBuilder: (BuildContext context, int index) {
                            final CatalogSource s = _sources![index];
                            final bool busy = _busyKey == s.key;
                            return ListTile(
                              key: ValueKey<String>('source-${s.key}'),
                              leading: CircleAvatar(child: Text(s.name.characters.first)),
                              title: Text(s.name),
                              subtitle: Text('v${s.version}${s.installed ? ' · 已安装' : ''}'),
                              trailing: busy
                                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                                  : s.installed
                                      ? TextButton(
                                          onPressed: () => _uninstall(s),
                                          child: const Text('卸载'),
                                        )
                                      : FilledButton.tonal(
                                          onPressed: () => _install(s),
                                          child: const Text('安装'),
                                        ),
                            );
                          },
                        ),
                ),
    );
  }
}
