/// `srcli smoke`：四链路 × 三媒体 + 四条错误路径的本地 fixture 验收。
///
/// **状态：接口先行（骨架已就绪，断言待集成）。**
/// 断言依赖 `packages/park_runtime`（`RuntimeHost` / `EngineFactory`，
/// 见 `docs/contracts/p1-api.md` 5.2）与 `harness/engine.js`（NDJSON 引擎，第 3 节），
/// 这两者不是本工具的写范围。因此：
///   - 依赖缺失 → 逐条打印 `依赖未就绪：<路径>`，退出码 **2**；
///   - 依赖齐了但断言还没接进来 → 打印计划表 + 明确说明，退出码 **3**；
///   - 两者都不会「假装通过」。
///
/// 断言接法：实现 [SmokeBackend]（拿 `RuntimeHost.invoke` 打本地 mock-server，
/// 用 `Schema.validate` 判形状），然后替换 [runSmoke] 里的 pending 分支即可；
/// 命令行、参数解析、报告表格、退出码都已经就位。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import '../manifest_io.dart';
import '../report.dart';
import '../util.dart';

/// 四条链路（`SPEC.md` 14.1）。
const List<String> kSmokeMethods = <String>[
  'feed',
  'search',
  'detail',
  'chapter'
];

/// 三条媒体。
const List<String> kSmokeKinds = <String>['comic', 'novel', 'video'];

/// P2 错误码矩阵：故障注入 → 期望错误码（`SPEC.md` 4.4 / 7.2 / 14.1）。
///
/// 覆盖 `E_BLOCKED / E_AUTH / E_NOTFOUND / E_NETWORK / E_TIMEOUT / E_PARSE / E_LIMIT`；
/// `E_HOST / E_UNSUPPORTED / E_INTERNAL` 由运行时单测覆盖（需要伪造请求/方法/引擎崩溃）。
const Map<String, String> kSmokeFaults = <String, String>{
  'fail=403': 'E_BLOCKED',
  'fail=401': 'E_AUTH',
  'fail=404': 'E_NOTFOUND',
  'fail=500': 'E_NETWORK',
  'delay=35000': 'E_TIMEOUT',
  'badjson=1': 'E_PARSE',
  'oversize=1': 'E_LIMIT',
};

/// 运行 `smoke` 需要的、不在本工具写范围内的依赖（相对仓库根）。
const List<String> kSmokeDeps = <String>[
  'packages/park_runtime/pubspec.yaml',
  'harness/engine.js',
  'fixtures/mock-server/bin/server.dart',
];

/// 报告表格的一行。
class SmokeRow {
  const SmokeRow({
    required this.target,
    required this.method,
    required this.kind,
    required this.status,
    this.durationMs,
    this.note = '',
    this.fault = false,
  });

  final String target;
  final String method;
  final String kind;

  /// `planned` / `pending` / `blocked` / `pass` / `fail`。
  final String status;
  final int? durationMs;
  final String note;

  /// `true` 表示这是一条错误路径（note 形如 `inject → 冻结表里的错误码`），
  /// 后端据此走故障注入而不是主路径断言。
  final bool fault;

  Map<String, Object?> toJson() => <String, Object?>{
        'target': target,
        'method': method,
        'kind': kind,
        'status': status,
        'durationMs': durationMs,
        'note': note,
      };
}

/// `smoke` 的参数。
class SmokeOptions {
  const SmokeOptions({
    this.pluginDirs = const <String>[],
    this.kinds = const <String>[],
    this.dryRun = false,
    this.asJson = false,
    this.baseUrl,
  });

  final List<String> pluginDirs;

  /// 只跑这些媒体；空表示按 manifest 的 `mediaKind`。
  final List<String> kinds;

  /// 只打印矩阵，不碰依赖、不判失败。
  final bool dryRun;
  final bool asJson;

  /// mock-server 地址；省略时集成阶段自行解析（`--port 0` 取随机端口）。
  final String? baseUrl;
}

/// 断言后端：集成阶段由 `park_runtime` 的实现填充。
///
/// 语义对齐 `RuntimeHost.invoke(sourceId, method, params)`，返回值已过 `Schema.validate`。
abstract class SmokeBackend {
  /// 跑一批计划行，返回带 `pass` / `fail` 的结果行。
  Future<List<SmokeRow>> execute(List<SmokeRow> planned);

  /// 释放引擎与 mock-server。
  Future<void> close();
}

/// 执行 `smoke`，返回退出码。
///
/// [backend] 是集成点：Lead 用 `RuntimeHost` 实现 [SmokeBackend] 后传进来，
/// 命令行的表格、退出码、JSON 输出都不用改。
Future<int> runSmoke(
  SmokeOptions options, {
  StringSink? out,
  StringSink? err,
  String? repoRoot,
  SmokeBackend? backend,
}) async {
  final StringSink o = out ?? stdout;
  final StringSink e = err ?? stderr;
  final String root = repoRoot ?? findRepoRoot(Directory.current.path);

  final List<String> targets = _resolveTargets(options.pluginDirs, root);
  final List<SmokeRow> planned = _plan(targets, options, root);

  if (options.dryRun) {
    _emit(planned, options.asJson, o);
    if (!options.asJson) {
      o.writeln('');
      o.writeln('# --dry-run：只打印计划矩阵（${planned.length} 条），不校验依赖也不判失败');
    }
    return SrExitCode.ok;
  }

  if (backend != null) {
    List<SmokeRow> results;
    try {
      results = await backend.execute(planned);
    } on Object catch (error) {
      e.writeln('smoke: 后端执行失败：$error');
      return SrExitCode.failed;
    } finally {
      await backend.close();
    }
    _emit(results, options.asJson, o);
    final int failed =
        results.where((SmokeRow row) => row.status == 'fail').length;
    e.writeln(
      failed == 0
          ? 'smoke: ${results.length} 条全部通过'
          : 'smoke: $failed / ${results.length} 条失败',
    );
    return failed == 0 ? SrExitCode.ok : SrExitCode.failed;
  }

  final List<String> missing = <String>[
    for (final String dep in kSmokeDeps)
      if (!File(joinPath(root, dep)).existsSync()) joinPath(root, dep),
  ];
  if (missing.isNotEmpty) {
    for (final String path in missing) {
      e.writeln('依赖未就绪：$path');
    }
    final List<SmokeRow> blocked = <SmokeRow>[
      for (final SmokeRow row in planned)
        SmokeRow(
          target: row.target,
          method: row.method,
          kind: row.kind,
          status: 'blocked',
          note: '依赖未就绪',
        ),
    ];
    _emit(blocked, options.asJson, o);
    e.writeln(
      'smoke 需要上面这些文件（由 runtime-dev / fixtures-dev 提供）；'
      '本工具不伪造通过，退出码 ${SrExitCode.depsMissing}',
    );
    return SrExitCode.depsMissing;
  }

  final List<SmokeRow> pending = <SmokeRow>[
    for (final SmokeRow row in planned)
      SmokeRow(
        target: row.target,
        method: row.method,
        kind: row.kind,
        status: 'pending',
        note: '断言待集成',
      ),
  ];
  _emit(pending, options.asJson, o);
  e.writeln(
    'smoke: 依赖已就绪，但断言尚未接入（Lead 集成阶段补齐 '
    'RuntimeHost + NodeEngineFactory + mock-server 启动），退出码 ${SrExitCode.notWired}',
  );
  if (options.baseUrl != null) {
    e.writeln('smoke: 已记录 --base-url ${options.baseUrl}');
  }
  return SrExitCode.notWired;
}

List<String> _resolveTargets(List<String> pluginDirs, String root) {
  if (pluginDirs.isNotEmpty) return pluginDirs;
  final Directory bundled = Directory(joinPath(root, 'fixtures/plugins'));
  if (bundled.existsSync()) {
    final List<String> dirs = bundled
        .listSync()
        .whereType<Directory>()
        .map((Directory d) => d.path)
        .toList()
      ..sort();
    if (dirs.isNotEmpty) return dirs;
  }
  return const <String>['<pluginDir>'];
}

List<SmokeRow> _plan(List<String> targets, SmokeOptions options, String root) {
  final List<SmokeRow> rows = <SmokeRow>[];
  for (final String target in targets) {
    final String label = basename(trimTrailingSlash(target));
    final Set<String> kinds = _kindsFor(target, options);
    for (final String method in kSmokeMethods) {
      for (final String kind in kSmokeKinds) {
        if (!kinds.contains(kind)) continue;
        rows.add(
          SmokeRow(
              target: label, method: method, kind: kind, status: 'planned'),
        );
      }
    }
    // 错误码矩阵：每个插件先跑 feed × 7；三媒体插件再补 search/detail/chapter × 7。
    final bool allKinds = kinds.length >= kSmokeKinds.length;
    final List<String> faultMethods = allKinds
        ? kSmokeMethods
        : const <String>['feed'];
    for (final String method in faultMethods) {
      for (final String inject in kSmokeFaults.keys) {
        // detail 的返回体受形状上限约束：5000 章 × 每字段上限 ≈ 1.2 MB，
        // 正常实现达不到 2 MB，`oversize` 对它不可达（见 docs/p2-notes.md）。
        if (method == 'detail' && inject == 'oversize=1') continue;
        rows.add(
          SmokeRow(
            target: label,
            method: method,
            kind: '-',
            status: 'planned',
            note: '$inject → ${kSmokeFaults[inject]}',
            fault: true,
          ),
        );
      }
    }
  }
  return rows;
}

Set<String> _kindsFor(String target, SmokeOptions options) {
  if (options.kinds.isNotEmpty) return options.kinds.toSet();
  if (Directory(target).existsSync()) {
    final ManifestLoad load = loadManifest(target);
    final Manifest? manifest = load.manifest;
    if (manifest != null) {
      return <String>[
        for (final MediaKind kind in manifest.mediaKinds) kind.wire,
      ].toSet();
    }
  }
  return kSmokeKinds.toSet();
}

void _emit(List<SmokeRow> rows, bool asJson, StringSink out) {
  if (asJson) {
    out.writeln(
      const JsonEncoder.withIndent('  ').convert(<String, Object?>{
        'rows': <Map<String, Object?>>[
          for (final SmokeRow r in rows) r.toJson()
        ],
      }),
    );
    return;
  }
  out.writeln(_table(rows));
}

String _table(List<SmokeRow> rows) {
  const List<String> headers = <String>['插件', '方法', '媒体', '状态', '耗时ms', '说明'];
  final List<List<String>> cells = <List<String>>[
    headers,
    for (final SmokeRow row in rows)
      <String>[
        row.target,
        row.method,
        row.kind,
        row.status,
        row.durationMs?.toString() ?? '-',
        row.note.isEmpty ? '-' : row.note,
      ],
  ];
  final List<int> widths = List<int>.filled(headers.length, 0);
  for (final List<String> line in cells) {
    for (int i = 0; i < headers.length; i++) {
      final int w = _displayWidth(line[i]);
      if (w > widths[i]) widths[i] = w;
    }
  }
  final StringBuffer sb = StringBuffer();
  for (final List<String> line in cells) {
    final List<String> padded = <String>[
      for (int i = 0; i < headers.length; i++) _pad(line[i], widths[i]),
    ];
    sb.writeln('${padded.join('  ')}'.trimRight());
  }
  return sb.toString().trimRight();
}

/// 粗略宽度：CJK 字符按 2 个字符宽。
int _displayWidth(String text) {
  int width = 0;
  for (final int rune in text.runes) {
    width += rune > 0x2E80 ? 2 : 1;
  }
  return width;
}

String _pad(String text, int width) {
  final int delta = width - _displayWidth(text);
  return delta <= 0 ? text : '$text${' ' * delta}';
}
