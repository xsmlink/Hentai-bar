/// Node 引擎壳的宿主侧客户端（契约 §3：NDJSON，一行一 JSON）。
///
/// ```text
/// 宿主 → 引擎: {"t":"load","dir":...} / {"t":"invoke","rid":"1",...} /
///              {"t":"bridgeResult","rid":"b1","ok":true,"result":{}} / {"t":"dispose"}
/// 引擎 → 宿主: {"t":"loaded",...} / {"t":"result","rid":"1",...} /
///              {"t":"bridge","rid":"b1","api":"fetch","args":{...}}
/// ```
///
/// 规则（契约 §3）：一个实例同时只跑一个 invoke；同一 `rid` 可有多条 `bridge`；
/// 未知 `t` 忽略；30 s 无 `result` 即杀进程并报 `E_TIMEOUT`；进程意外退出报
/// `E_INTERNAL`。
///
/// 它由 fixtures-dev 并行实现；本包单测用假引擎覆盖语义，不依赖 Node。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import 'bridge.dart';
import 'clock.dart';
import 'engine.dart';
import 'timeouts.dart';

/// 默认引擎脚本路径（相对仓库根）。
const String kDefaultEnginePath = 'harness/engine.js';

/// 起一个 Node 子进程并完成 `load` 握手。
class NodeEngineFactory implements EngineFactory {
  NodeEngineFactory({
    this.enginePath = kDefaultEnginePath,
    this.nodeExecutable = 'node',
    this.bridge,
    Clock? clock,
    this.loadTimeout = const Duration(seconds: 15),
    this.invokeTimeout = kInvokeTimeout,
    this.workingDirectory,
    void Function(String message)? log,
  })  : _clock = clock ?? const SystemClock(),
        _log = log;

  /// `engine.js` 路径。
  final String enginePath;

  /// `node` 可执行文件（Android 上由 App 打包的运行时给出绝对路径）。
  final String nodeExecutable;

  /// 桥：引擎发来的 `bridge` 请求转给它。
  final SourceBridge? bridge;

  final Duration loadTimeout;
  final Duration invokeTimeout;

  /// 引擎进程的工作目录；`null` 用插件目录。
  final String? workingDirectory;

  final Clock _clock;
  final void Function(String message)? _log;

  @override
  Future<EngineInstance> create(SourcePackage pkg) async {
    final Process process;
    try {
      process = await Process.start(
        nodeExecutable,
        <String>[enginePath, pkg.dir],
        workingDirectory: workingDirectory ?? pkg.dir,
      );
    } on ProcessException catch (error) {
      throw ParkError(
        ErrorCode.internal,
        'cannot start engine ($nodeExecutable $enginePath): ${error.message}',
        sourceKey: pkg.sourceId,
        cause: error,
      );
    }
    final NodeEngineClient client = NodeEngineClient(
      process: process,
      sourceId: pkg.sourceId,
      bridge: bridge,
      clock: _clock,
      invokeTimeout: invokeTimeout,
      loadTimeout: loadTimeout,
      log: _log,
    );
    await client.load(pkg.dir);
    return client;
  }
}

/// 一个 Node 引擎实例。
class NodeEngineClient implements EngineInstance {
  NodeEngineClient({
    required Process process,
    required this.sourceId,
    this.bridge,
    Clock? clock,
    this.invokeTimeout = kInvokeTimeout,
    this.loadTimeout = const Duration(seconds: 15),
    void Function(String message)? log,
  })  : _process = process,
        _clock = clock ?? const SystemClock(),
        _log = log {
    _stdoutSub = _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(_onLine, onError: _onTransportError);
    _stderrSub = _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((String line) => _log?.call('engine[$sourceId] stderr: $line'));
    unawaited(_process.exitCode.then(_onExit));
  }

  final Process _process;
  final String sourceId;
  final SourceBridge? bridge;
  final Duration invokeTimeout;
  final Duration loadTimeout;
  final Clock _clock;
  final void Function(String message)? _log;

  late final StreamSubscription<String> _stdoutSub;
  late final StreamSubscription<String> _stderrSub;

  final Map<String, Completer<Map<String, Object?>>> _pending =
      <String, Completer<Map<String, Object?>>>{};
  Completer<void>? _loaded;
  bool _dead = false;
  int _ridSeq = 0;
  int _bridgeSeq = 0;

  bool get isDead => _dead;

  /// `load` 握手。失败抛 [ParkError]（超时杀进程）。
  Future<void> load(String dir) async {
    if (_dead) {
      throw ParkError(
        ErrorCode.internal,
        'engine exited before load',
        sourceKey: sourceId,
      );
    }
    final Completer<void> loaded = Completer<void>();
    _loaded = loaded;
    _send(<String, Object?>{'t': 'load', 'dir': dir});
    await raceTimeout<void>(
      _clock,
      loaded.future,
      loadTimeout,
      onTimeout: () {
        unawaited(_kill());
        return ParkError(
          ErrorCode.timeout,
          'engine did not answer "load" in time',
          sourceKey: sourceId,
        );
      },
    );
  }

  @override
  Future<String> invoke(String method, Map<String, Object?> params) async {
    if (_dead) {
      throw ParkError(
        ErrorCode.internal,
        'engine process is gone',
        sourceKey: sourceId,
        method: method,
      );
    }
    final String rid = 'r${++_ridSeq}';
    final Completer<Map<String, Object?>> completer =
        Completer<Map<String, Object?>>();
    _pending[rid] = completer;
    _send(<String, Object?>{
      't': 'invoke',
      'rid': rid,
      'method': method,
      'params': params,
      'timeoutMs': invokeTimeout.inMilliseconds,
    });
    try {
      final Map<String, Object?> message = await raceTimeout<Map<String, Object?>>(
        _clock,
        completer.future,
        invokeTimeout,
        onTimeout: () {
          // 30 s 未收到 result：杀进程并报 E_TIMEOUT（契约 §3.3）。
          unawaited(_kill());
          return ParkError(
            ErrorCode.timeout,
            'engine did not answer "$method" in ${invokeTimeout.inSeconds}s',
            sourceKey: sourceId,
            method: method,
          );
        },
      );
      return jsonEncode(<String, Object?>{
        'ok': message['ok'] ?? false,
        'data': message['data'],
        'error': message['error'],
      });
    } finally {
      _pending.remove(rid);
    }
  }

  @override
  Future<void> dispose() async {
    if (_dead) return;
    _send(<String, Object?>{'t': 'dispose'});
    try {
      await _process.stdin.flush();
    } on Object {
      // stdin 已关闭，忽略。
    }
    await _kill();
  }

  // --- 内部 ---------------------------------------------------------------

  void _send(Map<String, Object?> message) {
    if (_dead) return;
    try {
      _process.stdin.write('${jsonEncode(message)}\n');
    } on Object catch (error) {
      _log?.call('engine[$sourceId]: write failed: $error');
    }
  }

  void _onLine(String line) {
    if (line.trim().isEmpty) return;
    Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      _log?.call('engine[$sourceId]: non-JSON line ignored: $line');
      return;
    }
    if (decoded is! Map<Object?, Object?>) {
      _log?.call('engine[$sourceId]: non-object line ignored: $line');
      return;
    }
    final Map<String, Object?> message = <String, Object?>{};
    decoded.forEach((Object? key, Object? value) => message['$key'] = value);
    switch (message['t']) {
      case 'loaded':
        _handleLoaded(message);
      case 'result':
        _handleResult(message);
      case 'bridge':
        unawaited(_handleBridge(message));
      default:
        // 未知 t 一律忽略（契约 §3）。
        break;
    }
  }

  void _handleLoaded(Map<String, Object?> message) {
    final Completer<void>? loaded = _loaded;
    if (loaded == null || loaded.isCompleted) return;
    if (message['ok'] == false) {
      final Object? error = message['error'];
      loaded.completeError(
        ParkError.fromJson(error, sourceKey: sourceId),
      );
      return;
    }
    loaded.complete();
  }

  void _handleResult(Map<String, Object?> message) {
    final String? rid = message['rid'] as String?;
    if (rid == null) return;
    final Completer<Map<String, Object?>>? completer = _pending.remove(rid);
    if (completer == null || completer.isCompleted) return;
    completer.complete(message);
  }

  Future<void> _handleBridge(Map<String, Object?> message) async {
    final String rid = message['rid'] as String? ?? 'b${++_bridgeSeq}';
    final String? api = message['api'] as String?;
    final Map<String, Object?> args = <String, Object?>{};
    final Object? rawArgs = message['args'];
    if (rawArgs is Map<Object?, Object?>) {
      rawArgs.forEach((Object? key, Object? value) => args['$key'] = value);
    }
    final SourceBridge? sourceBridge = bridge;
    if (api == null) {
      _sendBridgeError(rid, ErrorCode.internal, 'bridge request without api');
      return;
    }
    if (sourceBridge == null) {
      _sendBridgeError(
        rid,
        ErrorCode.internal,
        'host has no bridge wired to this engine',
      );
      return;
    }
    try {
      final Object? result = await sourceBridge.call(sourceId, api, args);
      _send(<String, Object?>{
        't': 'bridgeResult',
        'rid': rid,
        'ok': true,
        'result': result,
      });
    } on ParkError catch (error) {
      _sendBridgeError(rid, error.code, error.message);
    } on Object catch (error) {
      _sendBridgeError(rid, ErrorCode.internal, 'bridge failed: $error');
    }
  }

  void _sendBridgeError(String rid, ErrorCode code, String message) {
    _send(<String, Object?>{
      't': 'bridgeResult',
      'rid': rid,
      'ok': false,
      'error': <String, Object?>{'code': code.wire, 'message': message},
    });
  }

  void _onTransportError(Object error) {
    _log?.call('engine[$sourceId]: stdout error: $error');
  }

  void _onExit(int code) {
    if (_dead) return;
    _dead = true;
    _log?.call('engine[$sourceId]: exited with code $code');
    final ParkError error = ParkError(
      ErrorCode.internal,
      'engine exited unexpectedly (code $code)',
      sourceKey: sourceId,
    );
    for (final Completer<Map<String, Object?>> completer in _pending.values) {
      if (!completer.isCompleted) completer.completeError(error);
    }
    _pending.clear();
    final Completer<void>? loaded = _loaded;
    if (loaded != null && !loaded.isCompleted) loaded.completeError(error);
  }

  Future<void> _kill() async {
    if (_dead) return;
    _dead = true;
    try {
      await _process.stdin.close();
    } on Object {
      // 已关闭。
    }
    _process.kill(ProcessSignal.sigkill);
    _stdoutSub.cancel();
    _stderrSub.cancel();
    final ParkError error = ParkError(
      ErrorCode.internal,
      'engine process was killed',
      sourceKey: sourceId,
    );
    for (final Completer<Map<String, Object?>> completer in _pending.values) {
      if (!completer.isCompleted) completer.completeError(error);
    }
    _pending.clear();
  }
}
