import 'dart:convert';
import 'dart:io';

import 'package:srcli/srcli.dart';
import 'package:test/test.dart';

/// 建一个临时插件目录。
String makePlugin(
  Map<String, String> files, {
  String name = 'com.demo.test',
}) {
  final Directory root = Directory.systemTemp.createTempSync('srcli-lint-');
  final String dir = joinPath(root.path, name);
  Directory(dir).createSync(recursive: true);
  files.forEach((String path, String content) {
    final File file = File(joinPath(dir, path));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
  });
  return dir;
}

String sourceJson({
  String id = 'com.demo.test',
  int apiVersion = 1,
  List<String> hosts = const <String>['api.invalid'],
  String version = '0.1.0',
  List<String> mediaKind = const <String>['comic'],
}) {
  return jsonEncode(<String, Object?>{
    'id': id,
    'name': id,
    'version': version,
    'apiVersion': apiVersion,
    'mediaKind': mediaKind,
    'entry': 'main.js',
    'hosts': hosts,
    'capabilities': <String, Object?>{
      'feed': true,
      'search': true,
      'detail': true,
      'chapter': true,
    },
  });
}

String mainJs({String body = ''}) => '''
Source.register({
  async feed({ page }) { return { items: [], next: null }; },
  async search({ query }) { return { items: [], next: null }; },
  async detail({ id }) { return { work: { id, title: id, mediaKind: 'comic' }, chapters: [] }; },
  async chapter({ id }) { return { kind: 'comic', pages: [] }; },
});
$body
''';

void main() {
  group('lint', () {
    test('生成的骨架只有 1 条 hosts warning，零 error', () {
      final String dir = makePlugin(<String, String>{
        'source.json': buildSourceJson('com.demo.test'),
        'main.js': buildMainJs(),
        'README.md': '# x\n',
        'assets/.gitkeep': '',
      });
      final Report report = lintPlugin(dir);
      expect(report.errorCount, 0, reason: report.sorted().join('\n'));
      expect(report.warningCount, 1);
      expect(report.exitCode, 0);
      expect(report.issues.single.message, contains('hosts 为空'));
    });

    test('hosts 非空时零 warning', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(),
      });
      final Report report = lintPlugin(dir);
      expect(report.errorCount, 0, reason: report.sorted().join('\n'));
      expect(report.warningCount, 0);
    });

    test('hosts 为空 + id 与目录名不一致：两条 warning', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(hosts: const <String>[]),
        'main.js': mainJs(),
      }, name: 'other-dir');
      final Report report = lintPlugin(dir);
      expect(report.errorCount, 0);
      expect(report.warningCount, 2);
    });

    test('apiVersion 2 是 error（ManifestParser 覆盖）', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(apiVersion: 2),
        'main.js': mainJs(),
      });
      final Report report = lintPlugin(dir);
      expect(report.errorCount, 1);
      expect(report.issues.first.message, contains('apiVersion'));
      expect(report.exitCode, 1);
    });

    test('manifest 不是 JSON 时报 error 并带行号', () {
      final String dir = makePlugin(<String, String>{
        'source.json': '{"id": "com.demo.test",',
        'main.js': mainJs(),
      });
      final Report report = lintPlugin(dir);
      expect(report.hasError, isTrue);
      expect(report.issues.first.line, greaterThanOrEqualTo(1));
      expect(report.issues.first.message, contains('JSON'));
    });

    test('缺少 main.js 是 error', () {
      final String dir =
          makePlugin(<String, String>{'source.json': sourceJson()});
      final Report report = lintPlugin(dir);
      expect(report.hasError, isTrue);
      expect(
        report.issues.map((Issue i) => i.message).join(' '),
        contains('缺少 main.js'),
      );
    });

    for (final String api in <String>[
      'eval(',
      'new Function',
      'XMLHttpRequest',
      'require(',
      'process.',
      'WebSocket',
      'importScripts',
    ]) {
      test('禁用 API「$api」报 error', () {
        final String dir = makePlugin(<String, String>{
          'source.json': sourceJson(),
          'main.js': mainJs(body: 'const x = $api ;'),
        });
        expect(lintPlugin(dir).hasError, isTrue, reason: api);
      });
    }

    test('裸 fetch( 是 error，bridge.fetch( 放行', () {
      final String bad = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(body: 'async function f() { await fetch("x"); }'),
      });
      expect(lintPlugin(bad).hasError, isTrue);

      final String good = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(
          body: 'async function f() { await bridge.fetch({ url: "x" }); }',
        ),
      });
      final Report report = lintPlugin(good);
      expect(report.errorCount, 0, reason: report.sorted().join('\n'));
    });

    test('setTimeout 里的 fetch 不会被误判成 bridge', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(body: 'function f() { bridge["fetch"]; }'),
      });
      // bridge["fetch"] 不是 fetch( 调用，不报；确认没有引入奇怪的误判。
      expect(lintPlugin(dir).errorCount, 0);
    });

    test('冻结表外的错误码报 error，表内的不报', () {
      final String bad = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(
            body:
                'function f() { throw { code: "E_WHATEVER", message: "x" }; }'),
      });
      expect(lintPlugin(bad).hasError, isTrue);

      final String good = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': mainJs(
            body: 'function f() { throw { code: "E_AUTH", message: "x" }; }'),
      });
      expect(lintPlugin(good).errorCount, 0);
    });

    test('Source.register 缺方法报 error', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': "Source.register({\n  async feed() { return {}; },\n});",
      });
      final List<String> messages = lintPlugin(
        dir,
      ).issues.map((Issue i) => i.message).toList();
      expect(messages.where((String m) => m.contains('search')), isNotEmpty);
      expect(messages.where((String m) => m.contains('detail')), isNotEmpty);
      expect(messages.where((String m) => m.contains('chapter')), isNotEmpty);
    });

    test('未调用 Source.register 报 error', () {
      final String dir = makePlugin(<String, String>{
        'source.json': sourceJson(),
        'main.js': 'async function feed() { return {}; }\n',
      });
      expect(
        lintPlugin(dir).issues.map((Issue i) => i.message).join(' '),
        contains('未调用 Source.register'),
      );
    });
  });
}
