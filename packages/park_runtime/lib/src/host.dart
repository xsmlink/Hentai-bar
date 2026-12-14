/// `RuntimeHost`：宿主侧调用骨架（`SPEC.md` 5.4，逐条照抄）。
///
/// 1. registry 无此源 → `E_NOTFOUND`
/// 2. breaker 打开 → `E_BLOCKED`
/// 3. capabilities 未声明该方法 → `E_UNSUPPORTED`
/// 4. 入参 > 64 KB → `E_LIMIT`
/// 5. 执行超过 30 s → 回收实例 + `E_TIMEOUT`
/// 6. 返回体 > 2 MB → `E_LIMIT`；`Schema.validate` 失败原样抛 `E_PARSE`
/// 7. 引擎返回 `{ok:false, error}` → `ParkError.fromJson` 转换
/// 8. 成功清零熔断窗口
library;

import 'dart:convert';

import 'package:park_protocol/park_protocol.dart';

import 'breaker.dart';
import 'bridge.dart';
import 'clock.dart';
import 'engine.dart';
import 'pool.dart';
import 'registry.dart';
import 'timeouts.dart';

/// 一次非法调用（顺序与 `SPEC.md` 5.4 完全一致）。
class RuntimeHost {
  RuntimeHost({
    required EngineFactory factory,
    required SourceRegistry registry,
    required SourceBridge bridge,
    required InstancePool pool,
    required Breaker breaker,
    Duration invokeTimeout = kInvokeTimeout,
    Clock? clock,
    void Function(String message)? log,
  })  : _registry = registry,
        _bridge = bridge,
        _pool = pool,
        _breaker = breaker,
        _invokeTimeout = invokeTimeout,
        _clock = clock ?? const SystemClock(),
        _log = log,
        _factory = factory;

  final EngineFactory _factory;
  final SourceRegistry _registry;
  final SourceBridge _bridge;
  final InstancePool _pool;
  final Breaker _breaker;
  final Duration _invokeTimeout;
  final Clock _clock;
  final void Function(String message)? _log;

  int _requestSeq = 0;

  /// 当前引擎工厂（诊断用；真正的实例生命周期归池）。
  EngineFactory get engineFactory => _factory;

  /// 下一个请求 id（日志定位用）。
  String nextRequestId() => 'r${++_requestSeq}';

  /// 调用一个源的某个方法，返回已通过形状校验的结果。
  Future<Validated> invoke(
    String sourceId,
    String method,
    Map<String, Object?> params,
  ) async {
    // 1. 源不存在
    final SourcePackage? pkg = _registry.get(sourceId);
    if (pkg == null) {
      throw ParkError(
        ErrorCode.notfound,
        'source "$sourceId" is not installed',
        sourceKey: sourceId,
        method: method,
      );
    }
    // 2. 熔断打开
    if (_breaker.isOpen(sourceId)) {
      final BreakerSnapshot snapshot = _breaker.state(sourceId);
      throw ParkError(
        ErrorCode.blocked,
        'source "$sourceId" is temporarily unavailable '
        '(circuit open, ${snapshot.cooldownRemaining?.inMinutes ?? 0} min left)',
        sourceKey: sourceId,
        method: method,
      );
    }
    // 3. 能力未声明
    if (!pkg.manifest.capabilities.supports(method)) {
      throw ParkError(
        ErrorCode.unsupported,
        'source "$sourceId" does not declare capability "$method"',
        sourceKey: sourceId,
        method: method,
      );
    }
    // 4. 入参体积（≤ 64 KB）
    Schema.checkParams(method, params);

    _bridge.attach(pkg);
    final String rid = nextRequestId();
    final PooledInstance lease = await _pool.acquire(pkg);
    try {
      final String raw = await raceTimeout<String>(
        _clock,
        lease.instance.invoke(method, params),
        _invokeTimeout,
        onTimeout: () => ParkError(
          ErrorCode.timeout,
          'invoke exceeded ${_invokeTimeout.inSeconds}s',
          sourceKey: sourceId,
          method: method,
        ),
      );
      final Object? data = _unwrap(raw, sourceId: sourceId, method: method);
      // 6a. 返回体体积（≤ 2 MB）
      Schema.checkResult(method, data);
      // 6b. 形状校验（失败原样抛 E_PARSE）
      final Validated validated = Schema.validate(
        method,
        declaredKinds: pkg.mediaKinds,
        data: data,
      );
      // 8. 成功清零
      _breaker.success(sourceId);
      _log?.call('host: $rid $sourceId.$method ok');
      return validated;
    } on ParkError catch (error) {
      if (error.code == ErrorCode.timeout) {
        // 超时即回收该实例（`SPEC.md` 5.2）
        lease.discard(reason: EvictionReason.timeout);
      }
      _recordFailure(sourceId, method, rid, error);
      rethrow;
    } on Object catch (error) {
      final ParkError wrapped = ParkError(
        ErrorCode.internal,
        'engine failure: $error',
        sourceKey: sourceId,
        method: method,
        cause: error,
      );
      _recordFailure(sourceId, method, rid, wrapped);
      throw wrapped;
    } finally {
      lease.release();
    }
  }

  /// 关闭池与桥（退出应用 / 换源时）。
  Future<void> shutdown() async {
    await _pool.close();
    await _bridge.dispose();
  }

  // --- 内部 ---------------------------------------------------------------

  /// 拆引擎返回的 `{ok, data, error}`；`ok:false` 时用 `ParkError.fromJson`。
  Object? _unwrap(String raw, {required String sourceId, required String method}) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error) {
      throw ParkError(
        ErrorCode.internal,
        'engine returned malformed JSON: ${error.message}',
        sourceKey: sourceId,
        method: method,
        cause: error,
      );
    }
    if (decoded is! Map<Object?, Object?>) {
      throw ParkError(
        ErrorCode.internal,
        'engine result must be an object, got ${decoded.runtimeType}',
        sourceKey: sourceId,
        method: method,
      );
    }
    final Map<String, Object?> envelope = <String, Object?>{};
    decoded.forEach((Object? key, Object? value) => envelope['$key'] = value);
    final Object? error = envelope['error'];
    if (envelope['ok'] == false || error != null) {
      throw ParkError.fromJson(
        error ?? <String, Object?>{'code': ErrorCode.internal.wire, 'message': 'engine reported failure'},
        sourceKey: sourceId,
        method: method,
      );
    }
    if (!envelope.containsKey('data')) {
      throw ParkError(
        ErrorCode.internal,
        'engine result has no "data" field',
        sourceKey: sourceId,
        method: method,
      );
    }
    return envelope['data'];
  }

  void _recordFailure(
    String sourceId,
    String method,
    String rid,
    ParkError error,
  ) {
    _log?.call('host: $rid $sourceId.$method failed: ${error.code.wire} '
        '${error.message}');
    _breaker.fail(sourceId, error);
  }
}
