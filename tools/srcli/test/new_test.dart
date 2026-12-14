import 'dart:io';

import 'package:srcli/srcli.dart';
import 'package:test/test.dart';

void main() {
  group('new', () {
    test('生成骨架 → 立刻能过 lint（≤1 warning）', () async {
      final Directory root = Directory.systemTemp.createTempSync('srcli-new-');
      final StringBuffer out = StringBuffer();
      final StringBuffer err = StringBuffer();

      final int code = runNew(
        NewOptions(id: 'com.demo.test', dir: root.path),
        out: out,
        err: err,
      );
      expect(code, 0, reason: err.toString());

      final String dir = joinPath(root.path, 'com.demo.test');
      for (final String name in <String>[
        'source.json',
        'main.js',
        'README.md',
        'assets/.gitkeep',
      ]) {
        expect(File(joinPath(dir, name)).existsSync(), isTrue, reason: name);
      }

      final Report report = lintPlugin(dir);
      expect(report.errorCount, 0, reason: report.sorted().join('\n'));
      expect(report.warningCount, lessThanOrEqualTo(1));
      expect(report.exitCode, 0);
    });

    test('--flat 直接写进目标目录', () async {
      final Directory root = Directory.systemTemp.createTempSync('srcli-new-');
      final int code = runNew(
        NewOptions(id: 'com.demo.test', dir: root.path, flat: true),
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(code, 0);
      expect(File(joinPath(root.path, 'source.json')).existsSync(), isTrue);
    });

    test('非法 id 直接拒绝', () async {
      final Directory root = Directory.systemTemp.createTempSync('srcli-new-');
      final StringBuffer err = StringBuffer();
      final int code = runNew(
        NewOptions(id: 'Not A Valid Id', dir: root.path),
        out: StringBuffer(),
        err: err,
      );
      expect(code, 1);
      expect(err.toString(), contains('id'));
    });

    test('目标目录非空时拒绝，--force 覆盖', () async {
      final Directory root = Directory.systemTemp.createTempSync('srcli-new-');
      final String dir = joinPath(root.path, 'com.demo.test');
      Directory(dir).createSync(recursive: true);
      File(joinPath(dir, 'keep.txt')).writeAsStringSync('x');

      final int blocked = runNew(
        NewOptions(id: 'com.demo.test', dir: root.path),
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(blocked, 1);

      final int forced = runNew(
        NewOptions(id: 'com.demo.test', dir: root.path, force: true),
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(forced, 0);
      expect(File(joinPath(dir, 'source.json')).existsSync(), isTrue);
    });
  });

  group('cli', () {
    test('无参数给用法、退出码 64；help 退出码 0', () async {
      final StringBuffer out = StringBuffer();
      expect(await runCli(const <String>[], out: out, err: StringBuffer()), 64);
      expect(out.toString(), contains('srcli'));

      final StringBuffer help = StringBuffer();
      expect(
          await runCli(const <String>['help'], out: help, err: StringBuffer()),
          0);
      expect(help.toString(), contains('srcli new'));
    });

    test('lint 命令输出 level file:line message 并有正确退出码', () async {
      final Directory root = Directory.systemTemp.createTempSync('srcli-cli-');
      final String dir = joinPath(root.path, 'com.demo.test');
      Directory(dir).createSync(recursive: true);
      File(joinPath(dir, 'source.json'))
          .writeAsStringSync(buildSourceJson('com.demo.test'));
      File(joinPath(dir, 'main.js'))
          .writeAsStringSync('${buildMainJs()}\neval("1");\n');

      final StringBuffer out = StringBuffer();
      final int code =
          await runCli(<String>['lint', dir], out: out, err: StringBuffer());
      expect(code, 1);
      expect(out.toString(), contains('error $dir/main.js:'));
      expect(out.toString(), contains('eval('));
    });

    test('未知命令退出码 64', () async {
      final int code = await runCli(<String>['nope'],
          out: StringBuffer(), err: StringBuffer());
      expect(code, 64);
    });

    test('smoke --kind 非法值退出码 64', () async {
      final int code = await runCli(
        <String>['smoke', '--kind', 'audio', '--dry-run'],
        out: StringBuffer(),
        err: StringBuffer(),
      );
      expect(code, 64);
    });
  });
}
