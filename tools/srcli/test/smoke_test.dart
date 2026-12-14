import 'dart:convert';
import 'dart:io';

import 'package:srcli/srcli.dart';
import 'package:test/test.dart';

String makePlugin(String root, String id, List<String> kinds) {
  final String dir = joinPath(root, id);
  Directory(dir).createSync(recursive: true);
  File(joinPath(dir, 'source.json')).writeAsStringSync(
    jsonEncode(<String, Object?>{
      'id': id,
      'name': id,
      'version': '0.1.0',
      'apiVersion': 1,
      'mediaKind': kinds,
      'entry': 'main.js',
      'hosts': <String>['api.invalid'],
      'capabilities': <String, Object?>{
        'feed': true,
        'search': true,
        'detail': true,
        'chapter': true,
      },
    }),
  );
  File(joinPath(dir, 'main.js')).writeAsStringSync(buildMainJs());
  return dir;
}

void main() {
  group('smoke', () {
    test('--dry-run 按媒体展开 4 链路 + 7 条错误路径，退出码 0', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin = makePlugin(root.path, 'com.demo.multi', <String>[
        'comic',
        'novel',
      ]);
      final StringBuffer out = StringBuffer();
      final StringBuffer err = StringBuffer();

      final int code = await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin], dryRun: true),
        out: out,
        err: err,
        repoRoot: root.path,
      );

      expect(code, 0);
      // 4 方法 × 2 媒体 = 8；非三媒体插件只对 feed 跑 7 条错误码
      expect(RegExp('planned').allMatches(out.toString()).length, 15);
      expect(out.toString(), contains('com.demo.multi'));
      expect(out.toString(), contains('E_BLOCKED'));
      expect(err.toString(), isEmpty);
    });

    test('依赖缺失 → 依赖未就绪 + 退出码 2（不伪造通过）', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin =
          makePlugin(root.path, 'com.demo.comic', <String>['comic']);
      final StringBuffer out = StringBuffer();
      final StringBuffer err = StringBuffer();

      final int code = await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin]),
        out: out,
        err: err,
        repoRoot: root.path,
      );

      expect(code, 2);
      expect(err.toString(), contains('依赖未就绪：'));
      expect(err.toString(), contains('packages/park_runtime'));
      expect(out.toString(), contains('blocked'));
      // 没有任何一行是 pass
      expect(out.toString().contains(' pass'), isFalse);
    });

    test('依赖齐了但断言未接入 → 退出码 3', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin =
          makePlugin(root.path, 'com.demo.comic', <String>['comic']);
      for (final String dep in kSmokeDeps) {
        final File file = File(joinPath(root.path, dep));
        file.parent.createSync(recursive: true);
        file.writeAsStringSync('// stub\n');
      }
      final StringBuffer out = StringBuffer();
      final StringBuffer err = StringBuffer();

      final int code = await runSmoke(
        SmokeOptions(
            pluginDirs: <String>[plugin], baseUrl: 'http://127.0.0.1:8787'),
        out: out,
        err: err,
        repoRoot: root.path,
      );

      expect(code, 3);
      expect(out.toString(), contains('pending'));
      expect(err.toString(), contains('断言尚未接入'));
    });

    test('--json 输出可解析的行数组', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin =
          makePlugin(root.path, 'com.demo.comic', <String>['comic']);
      final StringBuffer out = StringBuffer();
      await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin], dryRun: true, asJson: true),
        out: out,
        err: StringBuffer(),
        repoRoot: root.path,
      );
      final Object? decoded = jsonDecode(out.toString());
      expect(decoded, isA<Map<String, Object?>>());
      final Map<String, Object?> map = decoded! as Map<String, Object?>;
      final List<Object?> rows = map['rows']! as List<Object?>;
      expect(rows.length, 11);
    });

    test('注入 backend：全 pass 退出码 0，有 fail 退出码 1', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin = makePlugin(root.path, 'com.demo.comic', <String>[
        'comic',
      ]);

      final _FakeBackend ok = _FakeBackend();
      final StringBuffer out = StringBuffer();
      final StringBuffer err = StringBuffer();
      final int passCode = await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin]),
        out: out,
        err: err,
        repoRoot: root.path,
        backend: ok,
      );
      expect(passCode, 0, reason: err.toString());
      expect(out.toString(), contains('pass'));
      expect(ok.closed, isTrue);

      final _FakeBackend bad = _FakeBackend(failMethod: 'detail');
      final int failCode = await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin]),
        out: StringBuffer(),
        err: StringBuffer(),
        repoRoot: root.path,
        backend: bad,
      );
      expect(failCode, 1);
    });

    test('backend 抛错 → 退出码 1，不当成功', () async {
      final Directory root =
          Directory.systemTemp.createTempSync('srcli-smoke-');
      final String plugin = makePlugin(root.path, 'com.demo.comic', <String>[
        'comic',
      ]);
      final StringBuffer err = StringBuffer();
      final int code = await runSmoke(
        SmokeOptions(pluginDirs: <String>[plugin]),
        out: StringBuffer(),
        err: err,
        repoRoot: root.path,
        backend: _FakeBackend(boom: true),
      );
      expect(code, 1);
      expect(err.toString(), contains('后端执行失败'));
    });
  });
}

class _FakeBackend implements SmokeBackend {
  _FakeBackend({this.failMethod, this.boom = false});

  final String? failMethod;
  final bool boom;
  bool closed = false;

  @override
  Future<List<SmokeRow>> execute(List<SmokeRow> planned) async {
    if (boom) throw StateError('engine exploded');
    return <SmokeRow>[
      for (final SmokeRow row in planned)
        SmokeRow(
          target: row.target,
          method: row.method,
          kind: row.kind,
          status: row.method == failMethod ? 'fail' : 'pass',
          durationMs: 5,
        ),
    ];
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}
