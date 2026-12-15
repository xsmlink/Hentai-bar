import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/catalog/http_catalog_repository.dart';
import 'package:park_app/domain/models/catalog_source.dart';

/// 源目录：解析用户的真实 index.json 形状、离线快照回退、安装落盘。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('仓库里的 Venera 源清单形状 {name,url,key,version} 可解析；坏条目跳过', () {
    // App 不再自带源：清单在仓库 sources/venera/index.json，由用户自行添加
    final List<Object?> raw = jsonDecode(
      File('../../sources/venera/index.json').readAsStringSync(),
    ) as List<Object?>;
    final List<CatalogSource> sources = <CatalogSource>[
      for (final Object? e in raw)
        if (CatalogSource.fromJson(e) case final CatalogSource s) s,
    ];
    expect(sources.length, 49);
    expect(sources.first.name, 'Komiic');
    expect(sources.first.key, 'Komiic');
    expect(sources.first.scriptUrl, startsWith('https://'));
    expect(sources.first.installed, isFalse);

    // 坏条目：缺 key / 非对象 / 空 url
    expect(CatalogSource.fromJson(<String, Object?>{'name': 'x', 'url': 'u'}), isNull);
    expect(CatalogSource.fromJson('nope'), isNull);
    expect(CatalogSource.fromJson(<String, Object?>{'key': '', 'name': 'x', 'url': 'u'}), isNull);
  });

  test('没填索引地址 → 空目录（App 不再自带任何源）', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('park-cat-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final HttpCatalogRepository repo = HttpCatalogRepository(
      indexUrl: '',
      scriptsDir: tmp,
      httpClient: _FakeHttpClient(script: ''),
    );
    expect(await repo.all(), isEmpty);
  });

  test('安装：经注入的 HTTP 客户端下载源脚本 → 校验 → 落盘 → 标记已安装', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('park-cat-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final String script = File('test/support/lanraragi_fixture.js').readAsStringSync();
    final _FakeHttpClient http = _FakeHttpClient(script: script);
    final HttpCatalogRepository repo = HttpCatalogRepository(
      indexUrl: 'https://index.invalid/index.json',
      scriptsDir: tmp,
      httpClient: http,
    );
    final List<CatalogSource> before = await repo.all();
    final CatalogSource lrr = before.firstWhere((CatalogSource s) => s.name == 'Lanraragi');
    expect(lrr.installed, isFalse);

    await repo.install(lrr.key);
    final File f = File('${tmp.path}/${lrr.key}.js');
    expect(f.existsSync(), isTrue);
    expect(f.readAsStringSync(), contains('extends ComicSource'));
    expect(http.requestedUrls, contains(lrr.scriptUrl));

    final List<CatalogSource> after = await repo.all();
    expect(after.firstWhere((CatalogSource s) => s.key == lrr.key).installed, isTrue);
    // 已安装的排在前面
    expect(after.first.installed, isTrue);

    await repo.uninstall(lrr.key);
    expect(f.existsSync(), isFalse);
    expect((await repo.all()).firstWhere((CatalogSource s) => s.key == lrr.key).installed, isFalse);
  });

  test('安装：脚本不是 Venera ComicSource 时拒绝并保持未安装', () async {
    final Directory tmp = Directory.systemTemp.createTempSync('park-cat-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final HttpCatalogRepository repo = HttpCatalogRepository(
      indexUrl: 'https://index.invalid/index.json',
      scriptsDir: tmp,
      httpClient: _FakeHttpClient(script: 'console.log("not a source")'),
    );
    final List<CatalogSource> all = await repo.all();
    await expectLater(repo.install(all.first.key), throwsA(isA<FormatException>()));
    expect(File('${tmp.path}/${all.first.key}.js').existsSync(), isFalse);
  });
}

/// 假 HTTP 客户端：index.json 返回一条目录，其它 URL 返回脚本。
class _FakeHttpClient implements HttpClient {
  _FakeHttpClient({required this.script});
  final String script;
  final List<String> requestedUrls = <String>[];

  static const String _indexBody =
      '[{"name":"Lanraragi","url":"https://example.invalid/lanraragi.js","key":"lanraragi","version":"1.0.0"}]';

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requestedUrls.add(url.toString());
    final _FakeRequest req = _FakeRequest(
      url.path.endsWith('index.json')
          ? _FakeResponse(200, _indexBody)
          : _FakeResponse(200, script),
    );
    return req;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this._res);
  final _FakeResponse _res;
  @override
  HttpHeaders get headers => _FakeHeaders();
  @override
  Future<HttpClientResponse> close() async => _res;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse implements HttpClientResponse {
  _FakeResponse(this.statusCode, this.body);
  @override
  final int statusCode;
  final String body;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(utf8.encode(body)).listen(onData, onDone: onDone, onError: onError, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
