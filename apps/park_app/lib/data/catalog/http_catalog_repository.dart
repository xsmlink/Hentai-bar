import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import '../../domain/models/catalog_source.dart';
import '../../domain/repositories/catalog_repository.dart';

/// 真实实现：从用户的 Venera `index.json` 读源目录；网络不可达时用打包的离线快照。
///
/// 不引入第三方 HTTP 库（`dart:io` 足够）；下载源脚本走 [HttpClient]，
/// 落到 [scriptsDir]（每源一个 `<key>.js`）。
class HttpCatalogRepository implements CatalogRepository {
  HttpCatalogRepository({
    required this.indexUrl,
    required this.scriptsDir,
    this.latency = Duration.zero,
    this.httpClient,
  });

  final String indexUrl;
  final Directory scriptsDir;
  final Duration latency;
  final HttpClient? httpClient;

  final Set<String> _installed = <String>{};
  final Set<String> _enabled = <String>{};
  List<CatalogSource>? _cache;

  @override
  Future<List<CatalogSource>> all() async {
    if (_cache != null) return _markInstalled(_cache!);
    await Future<void>.delayed(latency);
    List<Object?> raw;
    // 索引地址为空（未用 --dart-define 注入）时直接用打包快照，不发请求。
    if (indexUrl.trim().isEmpty) {
      raw = await _localSnapshot();
    } else {
      try {
        raw = await _fetchIndex();
      } catch (_) {
        raw = await _localSnapshot();
      }
    }
    final List<CatalogSource> sources = <CatalogSource>[
      for (final Object? e in raw)
        if (CatalogSource.fromJson(e) case final CatalogSource s) s,
    ];
    _cache = sources;
    return _markInstalled(sources);
  }

  List<CatalogSource> _markInstalled(List<CatalogSource> sources) {
    final List<CatalogSource> out = <CatalogSource>[
      for (final CatalogSource s in sources)
        s.copyWith(installed: _installed.contains(s.key)),
    ];
    // 已安装的排前面，其余保持索引顺序
    out.sort((CatalogSource a, CatalogSource b) {
      if (a.installed != b.installed) return a.installed ? -1 : 1;
      return 0;
    });
    return out;
  }

  Future<List<Object?>> _fetchIndex() async {
    final HttpClient client = httpClient ?? HttpClient();
    final HttpClientRequest req = await client.getUrl(Uri.parse(indexUrl));
    req.headers.set('accept', 'application/json');
    final HttpClientResponse res = await req.close();
    if (res.statusCode != 200) throw HttpException('index ${res.statusCode}');
    final String body = await utf8.decoder.bind(res).join();
    final Object? decoded = jsonDecode(body);
    if (decoded is! List) throw const FormatException('index.json is not an array');
    return decoded;
  }

  Future<List<Object?>> _localSnapshot() async {
    final String body = await rootBundle.loadString('assets/venera_index.json');
    final Object? decoded = jsonDecode(body);
    return decoded is List ? decoded : const <Object?>[];
  }

  @override
  Future<void> install(String key) async {
    final List<CatalogSource> sources = await all();
    final CatalogSource? source = sources.where((CatalogSource s) => s.key == key).firstOrNull;
    if (source == null) throw StateError('unknown source $key');
    if (!scriptsDir.existsSync()) scriptsDir.createSync(recursive: true);
    final HttpClient client = httpClient ?? HttpClient();
    final HttpClientRequest req = await client.getUrl(Uri.parse(source.scriptUrl));
    final HttpClientResponse res = await req.close();
    if (res.statusCode != 200) throw HttpException('script ${res.statusCode}');
    final String code = await utf8.decoder.bind(res).join();
    if (!code.contains('extends ComicSource')) {
      throw const FormatException('not a Venera ComicSource');
    }
    final File file = File('${scriptsDir.path}/$key.js');
    await file.writeAsString(code, flush: true);
    _installed.add(key);
    _enabled.add(key);
  }

  @override
  Future<void> uninstall(String key) async {
    final File file = File('${scriptsDir.path}/$key.js');
    if (file.existsSync()) await file.delete();
    _installed.remove(key);
    _enabled.remove(key);
  }

  @override
  Future<String?> scriptOf(String key) async {
    final File file = File('${scriptsDir.path}/$key.js');
    if (!file.existsSync()) return null;
    return file.readAsString();
  }

  @override
  Future<void> setEnabled(String key, {required bool enabled}) {
    if (enabled) {
      _enabled.add(key);
    } else {
      _enabled.remove(key);
    }
    return Future<void>.value();
  }
}
