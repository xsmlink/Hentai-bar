/// `srcli smoke` 的真后端：把 `park_runtime` + `harness/engine.js` + `fixtures/mock-server`
/// 串起来跑四链路与四条错误路径（`SPEC.md` 14.1，`docs/contracts/p1-api.md` 6）。
///
/// 只跑本地 fixture：mock-server 用 `--port 0` 起在回环地址上，插件按
/// `bridge.store('baseUrl')` 拿到实际地址；不连任何真实站点。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';

import 'commands/smoke_command.dart';
import 'util.dart';

/// 一次 smoke 的失败（内部用，转成 `fail` 行）。
class _SmokeFailure implements Exception {
  _SmokeFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 每个「源 × 媒体」第一次用到时解析出来的上下文。
class _KindContext {
  _KindContext({required this.workId, required this.workTitle});

  String workId;
  String workTitle;
  String? _chapterId;

  String get chapterId => _chapterId ?? '';
  set chapterId(String value) => _chapterId = value;
}

/// 串起真实运行时的 smoke 后端。
class RuntimeSmokeBackend implements SmokeBackend {
  RuntimeSmokeBackend({
    required this.repoRoot,
    required this.pluginDirs,
    this.baseUrl,
    this.verbose = false,
    void Function(String message)? log,
  }) : _log = log;

  final String repoRoot;
  final List<String> pluginDirs;

  /// 实际要跑的插件目录：`pluginDirs` 为空时取 `fixtures/plugins/` 下全部。
  List<String> get _dirs {
    if (pluginDirs.isNotEmpty) return pluginDirs;
    final Directory bundled = Directory(joinPath(repoRoot, 'fixtures/plugins'));
    if (!bundled.existsSync()) return const <String>[];
    final List<String> dirs = bundled
        .listSync()
        .whereType<Directory>()
        .map((Directory d) => d.path)
        .toList()
      ..sort();
    return dirs;
  }

  /// 外部已起好的 mock-server 地址；`null` 表示自己起一个随机端口的。
  final String? baseUrl;

  /// 打印引擎与桥的日志（排查用）。
  final bool verbose;

  final void Function(String message)? _log;

  Process? _server;
  String _base = '';
  final List<StreamSubscription<String>> _subs = <StreamSubscription<String>>[];

  final Map<String, SourcePackage> _packages = <String, SourcePackage>{};
  final Map<String, List<ParkError>> _errors = <String, List<ParkError>>{};

  late final Clock _clock;
  late final MemorySourceRegistry _registry;
  late final SourceBridge _bridge;
  late final InstancePool _pool;
  late final Breaker _breaker;
  late final RuntimeHost _host;

  /// 超时类用例用的短超时宿主（2 s）。它和 [_host] 共用工厂、池、桥与熔断器，
  /// 只把「单次调用超时」调小：P1 已用真实的 15 s fetch / 30 s invoke 验过一次，
  /// 矩阵里每条超时都真等 15 s 会让 smoke 变成分钟级。
  late final RuntimeHost _fastHost;

  bool _ready = false;

  /// 起 mock-server + 运行时；失败直接抛出。
  Future<void> _ensureReady() async {
    if (_ready) return;
    _base = baseUrl ?? await _startServer();

    _clock = const SystemClock();
    _registry = MemorySourceRegistry();
    _bridge = SourceBridge(
      clock: _clock,
      log: verbose ? _emit : null,
    );
    final NodeEngineFactory factory = NodeEngineFactory(
      enginePath: joinPath(repoRoot, 'harness/engine.js'),
      bridge: _bridge,
      clock: _clock,
      workingDirectory: repoRoot,
      log: verbose ? _emit : null,
    );
    _pool = InstancePool(
      factory: factory,
      clock: _clock,
      hooks: <PoolEvictionHook>[_flushHook],
      log: verbose ? _emit : null,
    );
    // smoke 不是熔断的功能测试（`park_runtime/test/breaker_test.dart` 已有），
    // 矩阵里连续注入失败会误触发熔断，这里把阈值放到极大。
    _breaker = Breaker(clock: _clock, threshold: 1 << 30);
    _host = RuntimeHost(
      factory: factory,
      registry: _registry,
      bridge: _bridge,
      pool: _pool,
      breaker: _breaker,
      log: verbose ? _emit : null,
    );
    _fastHost = RuntimeHost(
      factory: factory,
      registry: _registry,
      bridge: _bridge,
      pool: _pool,
      breaker: _breaker,
      invokeTimeout: const Duration(seconds: 2),
      log: verbose ? _emit : null,
    );

    for (final String dir in _dirs) {
      final SourcePackage pkg = _loadPackage(dir);
      _packages[pkg.sourceId] = pkg;
      _registry.put(pkg);
      _bridge.attach(pkg);
      // baseUrl 走既有的 store 通道，不新增协议字段。
      await _bridge.call(pkg.sourceId, 'store.set', <String, Object?>{
        'key': 'baseUrl',
        'value': _base,
      });
    }
    _ready = true;
  }

  Future<void> _flushHook(SourcePackage pkg, EvictionReason reason) =>
      _bridge.flush(pkg.sourceId);

  void _emit(String message) => (_log ?? stderr.writeln)(message);

  SourcePackage _loadPackage(String dir) {
    final String abs = trimTrailingSlash(Directory(dir).absolute.path);
    final File manifestFile = File(joinPath(abs, 'source.json'));
    if (!manifestFile.existsSync()) {
      throw _SmokeFailure('缺少 source.json：${manifestFile.path}');
    }
    final Manifest manifest;
    try {
      manifest = ManifestParser.parse(jsonDecode(manifestFile.readAsStringSync()));
    } on FormatException catch (e) {
      throw _SmokeFailure('source.json 不是合法 JSON：${e.message}');
    }
    return SourcePackage(sourceId: manifest.id, dir: abs, manifest: manifest);
  }

  Future<String> _startServer() async {
    final String serverDir = joinPath(repoRoot, 'fixtures/mock-server');
    final Process process = await Process.start(
      Platform.resolvedExecutable,
      <String>['run', 'bin/server.dart', '--port', '0'],
      workingDirectory: serverDir,
    );
    _server = process;
    final Completer<String> ready = Completer<String>();
    final Timer timer = Timer(const Duration(seconds: 40), () {
      if (!ready.isCompleted) {
        ready.completeError(_SmokeFailure('mock-server 启动超时（40s）'));
      }
    });
    _subs.add(process.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (String line) {
        if (verbose) stderr.writeln('[mock] $line');
        final RegExpMatch? hit = RegExp(r'listening on (\S+)').firstMatch(line);
        if (hit != null && hit.group(1)!.startsWith('http') && !ready.isCompleted) {
          timer.cancel();
          ready.complete(hit.group(1));
        }
      },
    ));
    _subs.add(process.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (String line) {
        if (verbose) stderr.writeln('[mock:err] $line');
      },
    ));
    unawaited(process.exitCode.then((int code) {
      if (!ready.isCompleted) {
        timer.cancel();
        ready.completeError(_SmokeFailure('mock-server 提前退出（code=$code）'));
      }
    }));
    final String url = await ready.future;
    _emit('[smoke] mock-server $url');
    return url;
  }

  @override
  Future<List<SmokeRow>> execute(List<SmokeRow> planned) async {
    await _ensureReady();
    final List<SmokeRow> results = <SmokeRow>[];
    final Map<String, _KindContext> contexts = <String, _KindContext>{};
    final Set<String> timeoutChecked = <String>{};

    for (final SmokeRow row in planned) {
      final String label = row.target;
      final SourcePackage? pkg = _packages[label];
      if (pkg == null) {
        results.add(_row(row, 'fail', note: '插件未登记（找不到 $label）'));
        continue;
      }
      try {
        if (row.fault) {
          if (row.note.contains('delay') && timeoutChecked.contains(row.method)) {
            results.add(_row(row, 'skip', note: '35 s 延迟用例已在其它插件覆盖（避免重复等待）'));
            continue;
          }
          final Stopwatch sw = Stopwatch()..start();
          await _runFaultRow(pkg, row);
          sw.stop();
          if (row.note.contains('delay')) timeoutChecked.add(row.method);
          results.add(_row(row, 'pass', duration: sw.elapsedMilliseconds));
          continue;
        }

        final MediaKind kind = MediaKind.byWire(row.kind)!;
        final _KindContext context = contexts.putIfAbsent(
          '${pkg.sourceId}#${kind.wire}',
          () => _KindContext(workId: '', workTitle: ''),
        );
        final Stopwatch sw = Stopwatch()..start();
        String note = '';
        switch (row.method) {
          case kMethodFeed:
            note = await _runFeed(pkg, kind, context);
          case kMethodSearch:
            note = await _runSearch(pkg, kind, context);
          case kMethodDetail:
            note = await _runDetail(pkg, kind, context);
          case kMethodChapter:
            note = await _runChapter(pkg, kind, context);
          default:
            throw _SmokeFailure('未知方法 ${row.method}');
        }
        sw.stop();
        final int elapsed = sw.elapsedMilliseconds;
        final int budget = _budgetMs(row.method);
        if (elapsed > budget) {
          results.add(_row(row, 'fail',
              duration: elapsed, note: '$note；耗时 $elapsed ms > 阈值 $budget ms（SPEC 14.1）'));
          continue;
        }
        results.add(_row(row, 'pass', duration: elapsed, note: note));
      } on ParkError catch (error) {
        _errors.putIfAbsent(pkg.sourceId, () => <ParkError>[]).add(error);
        results.add(_row(row, 'fail', note: '${error.code.wire}: ${error.message}'));
      } on _SmokeFailure catch (error) {
        results.add(_row(row, 'fail', note: error.message));
      } on Object catch (error) {
        results.add(_row(row, 'fail', note: '异常：$error'));
      }
    }
    return results;
  }

  // --- 主路径 -------------------------------------------------------------

  Future<String> _runFeed(SourcePackage pkg, MediaKind kind, _KindContext context) async {
    final Map<String, Object?> filter = <String, Object?>{'kind': kind.wire};
    final Validated first = await _host.invoke(pkg.sourceId, kMethodFeed, <String, Object?>{
      'page': 1,
      'filter': filter,
    });
    final FeedPage page1 = first.feed!;
    if (page1.items.isEmpty) throw _SmokeFailure('feed 第一页没有条目');
    if (page1.next == null) throw _SmokeFailure('feed 第一页没有游标（mock 数据应有两页）');
    for (final Work work in page1.items) {
      if (work.mediaKind != kind) {
        throw _SmokeFailure('feed 返回 ${work.mediaKind.wire}，请求的是 ${kind.wire}');
      }
    }
    final Validated second = await _host.invoke(pkg.sourceId, kMethodFeed, <String, Object?>{
      'page': 2,
      'filter': filter,
    });
    final FeedPage page2 = second.feed!;
    if (page2.next != null) {
      throw _SmokeFailure('feed 第二页 next 应为 null，实际 "${page2.next}"');
    }
    context
      ..workId = page1.items.first.id
      ..workTitle = page1.items.first.title;
    return 'items=${page1.items.length}+${page2.items.length} 游标=可用 首条=${context.workId}';
  }

  Future<String> _runSearch(SourcePackage pkg, MediaKind kind, _KindContext context) async {
    final Validated validated = await _host.invoke(pkg.sourceId, kMethodSearch, <String, Object?>{
      'query': '',
      'page': 1,
      'filter': <String, Object?>{'kind': kind.wire},
    });
    final FeedPage page = validated.feed!;
    if (page.items.isEmpty) throw _SmokeFailure('search 没有条目');
    if (context.workId.isEmpty) {
      context
        ..workId = page.items.first.id
        ..workTitle = page.items.first.title;
    }
    return 'items=${page.items.length}';
  }

  Future<String> _runDetail(SourcePackage pkg, MediaKind kind, _KindContext context) async {
    if (context.workId.isEmpty) {
      await _runFeed(pkg, kind, context);
    }
    final Validated validated = await _host.invoke(pkg.sourceId, kMethodDetail, <String, Object?>{
      'id': context.workId,
      'filter': <String, Object?>{'kind': kind.wire},
    });
    final DetailResult detail = validated.detail!;
    if (detail.work.id != context.workId) {
      throw _SmokeFailure('detail 返回的 work.id=${detail.work.id}，请求的是 ${context.workId}');
    }
    if (detail.chapters.isEmpty) throw _SmokeFailure('detail 没有章节');
    context.chapterId = detail.chapters.first.id;
    return 'chapters=${detail.chapters.length} 首章=${context.chapterId}';
  }

  Future<String> _runChapter(SourcePackage pkg, MediaKind kind, _KindContext context) async {
    if (context.chapterId.isEmpty) {
      await _runDetail(pkg, kind, context);
    }
    final Validated validated = await _host.invoke(pkg.sourceId, kMethodChapter, <String, Object?>{
      'id': context.chapterId,
      'filter': <String, Object?>{'kind': kind.wire},
    });
    final ChapterPayload payload = validated.chapter!;
    if (payload.kind != kind) {
      throw _SmokeFailure('chapter 载荷是 ${payload.kind.wire}，请求的是 ${kind.wire}');
    }
    switch (payload) {
      case ComicPayload(:final List<ComicPage> pages):
        if (pages.isEmpty) throw _SmokeFailure('漫画页为空');
        return 'pages=${pages.length}';
      case NovelPayload(:final String content, :final String format):
        if (content.isEmpty) throw _SmokeFailure('小说正文为空');
        return 'format=$format chars=${content.runes.length}';
      case VideoPayload(:final List<VideoStream> streams):
        if (streams.isEmpty) throw _SmokeFailure('视频流为空');
        return 'streams=${streams.length} type=${streams.first.type}';
    }
  }

  // --- 错误路径 -----------------------------------------------------------

  /// 单条错误路径：按 note 的 `inject → 冻结表里的错误码` 注入，断言错误码。
  Future<void> _runFaultRow(SourcePackage pkg, SmokeRow row) async {
    final List<String> parts = row.note.split('→');
    if (parts.length != 2) throw _SmokeFailure('无法解析错误路径：${row.note}');
    final String inject = parts[0].trim();
    final String expected = parts[1].trim();
    final int eq = inject.indexOf('=');
    if (eq <= 0) throw _SmokeFailure('无法解析故障注入：$inject');
    final Map<String, Object?> filter = <String, Object?>{
      inject.substring(0, eq): inject.substring(eq + 1),
    };
    final RuntimeHost host = inject.startsWith('delay') ? _fastHost : _host;
    final Map<String, Object?> params = switch (row.method) {
      kMethodFeed || kMethodSearch => <String, Object?>{
          'page': 1,
          'filter': filter,
          if (row.method == kMethodSearch) 'query': '',
        },
      kMethodDetail || kMethodChapter => <String, Object?>{
          'id': 'inject-probe',
          'filter': filter,
        },
      _ => <String, Object?>{'filter': filter},
    };
    try {
      await host.invoke(pkg.sourceId, row.method, params);
    } on ParkError catch (error) {
      if (error.code.wire != expected) {
        throw _SmokeFailure('期望 $expected，实际 ${error.code.wire}（${error.message}）');
      }
      return;
    }
    throw _SmokeFailure('期望 $expected，实际调用成功返回');
  }

  /// 单条主路径的耗时阈值（`SPEC.md` 14.1：feed < 800 ms，detail < 1.2 s，chapter < 1.5 s）。
  int _budgetMs(String method) => switch (method) {
        kMethodFeed || kMethodSearch => 800,
        kMethodDetail => 1200,
        kMethodChapter => 1500,
        _ => 1500,
      };

  // --- 收尾 ---------------------------------------------------------------

  @override
  Future<void> close() async {
    for (final StreamSubscription<String> sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    if (_ready) {
      try {
        await _pool.close();
        await _bridge.dispose();
      } on Object catch (error) {
        _emit('[smoke] 收尾异常：$error');
      }
      _ready = false;
    }
    final Process? server = _server;
    _server = null;
    if (server != null) {
      server.kill(ProcessSignal.sigterm);
      await server.exitCode.timeout(const Duration(seconds: 5), onTimeout: () => -1);
    }
  }

  SmokeRow _row(
    SmokeRow row,
    String status, {
    int? duration,
    String note = '',
  }) =>
      SmokeRow(
        target: row.target,
        method: row.method,
        kind: row.kind,
        status: status,
        durationMs: duration,
        note: note,
      );
}
