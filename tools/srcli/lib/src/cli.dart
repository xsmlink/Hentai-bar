/// `srcli` 的命令行解析与分发。
///
/// 单独拆出来是为了让 `test/` 能直接调 [runCli]，不必起子进程。
library;

import 'dart:io';

import 'commands/lint_command.dart';
import 'commands/new_command.dart';
import 'commands/pack_command.dart';
import 'commands/smoke_command.dart';
import 'smoke_backend_runtime.dart';
import 'report.dart';
import 'util.dart';

/// 用法说明。
const String kUsage = '''
srcli —— 源插件工具链（SPEC 第 14 章）

用法：
  srcli new <id> --dir <path> [--flat] [--force]
  srcli lint <pluginDir> [--json]
  srcli pack <pluginDir> [--out <dir>] [--no-lint]
  srcli smoke [pluginDir ...] [--kind comic,novel,video] [--dry-run] [--json] [--base-url URL] [--verbose]

命令：
  new     生成插件骨架：source.json / main.js / README.md / assets/.gitkeep
          --dir 给父目录时建在 <path>/<id>；--flat 直接写进 <path>
  lint    静态检查，输出 `level file:line message`；有 error 时退出码 1
  pack    按 SPEC 13.1 打 zip、算 sha256，stdout 打印可粘进 index.json 的条目
  smoke   四链路 × 三媒体 + 四条错误路径（依赖 park_runtime 与 harness/engine.js）

退出码：
  0 成功   1 校验失败   2 smoke 依赖未就绪   3 smoke 断言未接入   64 用法错误

例子：
  dart run tools/srcli/bin/srcli.dart new com.demo.test --dir /tmp/plugins
  dart run tools/srcli/bin/srcli.dart lint /tmp/plugins/com.demo.test
  dart run tools/srcli/bin/srcli.dart pack /tmp/plugins/com.demo.test --out /tmp/dist
  dart run tools/srcli/bin/srcli.dart smoke fixtures/plugins/com.demo.comic --dry-run
''';

/// 解析并执行；返回进程退出码。
Future<int> runCli(List<String> args,
    {StringSink? out, StringSink? err}) async {
  final StringSink o = out ?? stdout;
  final StringSink e = err ?? stderr;

  if (args.isEmpty) {
    o.writeln(kUsage);
    return SrExitCode.usage;
  }
  if (args.first == 'help' || args.first == '--help' || args.first == '-h') {
    o.writeln(kUsage);
    return SrExitCode.ok;
  }

  final String command = args.first;
  final _Parsed parsed = _Parsed.parse(args.skip(1).toList());

  switch (command) {
    case 'new':
      if (parsed.positional.isEmpty) {
        e.writeln('用法：srcli new <id> --dir <path> [--flat] [--force]');
        return SrExitCode.usage;
      }
      final String? dir = parsed.value('dir');
      if (dir == null) {
        e.writeln('用法：srcli new <id> --dir <path>（缺 --dir）');
        return SrExitCode.usage;
      }
      return runNew(
        NewOptions(
          id: parsed.positional.first,
          dir: dir,
          flat: parsed.has('flat'),
          force: parsed.has('force'),
        ),
        out: o,
        err: e,
      );

    case 'lint':
      final String dir =
          parsed.positional.isEmpty ? '.' : parsed.positional.first;
      final Report report = lintPlugin(dir);
      if (parsed.has('json')) {
        o.writeln(_reportJson(report));
      } else {
        for (final Issue issue in report.sorted()) {
          o.writeln(issue.format());
        }
      }
      e.writeln(
        _summary(report.errorCount, report.warningCount, dir),
      );
      return report.exitCode;

    case 'pack':
      if (parsed.positional.isEmpty) {
        e.writeln('用法：srcli pack <pluginDir> [--out <dir>] [--no-lint]');
        return SrExitCode.usage;
      }
      final PackOutcome outcome = runPack(
        PackOptions(
          pluginDir: parsed.positional.first,
          outDir: parsed.value('out'),
          skipLint: parsed.has('no-lint'),
        ),
        out: o,
        err: e,
      );
      return outcome.exitCode;

    case 'smoke':
      final List<String> kinds = <String>[
        for (final String raw in (parsed.value('kind') ?? '').split(','))
          if (raw.trim().isNotEmpty) raw.trim(),
      ];
      final List<String> unknown = <String>[
        for (final String kind in kinds)
          if (!kSmokeKinds.contains(kind)) kind,
      ];
      if (unknown.isNotEmpty) {
        e.writeln('未知媒体：${unknown.join(', ')}（可用：${kSmokeKinds.join(', ')}）');
        return SrExitCode.usage;
      }
      final String root = findRepoRoot(Directory.current.path);
      final bool dryRun = parsed.has('dry-run');
      // 依赖齐了才建真后端；否则 runSmoke 会自己走「依赖未就绪」分支。
      SmokeBackend? backend;
      if (!dryRun) {
        final List<String> deps = <String>[
          'packages/park_runtime/pubspec.yaml',
          'harness/engine.js',
          'fixtures/mock-server/bin/server.dart',
        ];
        final bool ready = deps.every((String dep) => File(joinPath(root, dep)).existsSync());
        if (ready) {
          backend = RuntimeSmokeBackend(
            repoRoot: root,
            pluginDirs: parsed.positional,
            baseUrl: parsed.value('base-url'),
            verbose: parsed.has('verbose'),
          );
        }
      }
      return await runSmoke(
        SmokeOptions(
          pluginDirs: parsed.positional,
          kinds: kinds,
          dryRun: dryRun,
          asJson: parsed.has('json'),
          baseUrl: parsed.value('base-url'),
        ),
        out: o,
        err: e,
        repoRoot: root,
        backend: backend,
      );

    default:
      e.writeln('未知命令：$command');
      o.writeln(kUsage);
      return SrExitCode.usage;
  }
}

String _summary(int errors, int warnings, String dir) {
  final String head = errors == 0 ? '通过' : '失败';
  return '$head：$dir（error $errors / warning $warnings）';
}

String _reportJson(Report report) {
  final StringBuffer sb = StringBuffer('{"issues":[');
  final List<Issue> issues = report.sorted();
  for (int i = 0; i < issues.length; i++) {
    final Issue issue = issues[i];
    if (i > 0) sb.write(',');
    sb.write(
      '{"level":"${issue.level.wire}","file":${_jsonString(issue.file)},'
      '"line":${issue.line},"message":${_jsonString(issue.message)}}',
    );
  }
  sb.write('],"errorCount":${report.errorCount},'
      '"warningCount":${report.warningCount}}');
  return sb.toString();
}

String _jsonString(String text) {
  final String escaped = text
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"')
      .replaceAll('\n', r'\n');
  return '"$escaped"';
}

/// `--flag` / `--key value` / `--key=value` 的最小解析器。
class _Parsed {
  _Parsed(this.positional, this._values, this._flags);

  final List<String> positional;
  final Map<String, String> _values;
  final Set<String> _flags;

  static _Parsed parse(List<String> args) {
    final List<String> positional = <String>[];
    final Map<String, String> values = <String, String>{};
    final Set<String> flags = <String>{};
    for (int i = 0; i < args.length; i++) {
      final String arg = args[i];
      if (!arg.startsWith('--')) {
        positional.add(arg);
        continue;
      }
      final String body = arg.substring(2);
      final int eq = body.indexOf('=');
      if (eq >= 0) {
        values[body.substring(0, eq)] = body.substring(eq + 1);
        continue;
      }
      final bool hasValue =
          i + 1 < args.length && !args[i + 1].startsWith('--');
      if (hasValue) {
        values[body] = args[i + 1];
        i++;
      } else {
        flags.add(body);
      }
    }
    return _Parsed(positional, values, flags);
  }

  String? value(String key) => _values[key];

  bool has(String key) => _flags.contains(key) || _values.containsKey(key);
}
