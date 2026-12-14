/// 实例池（`SPEC.md` 5.2）。
///
/// 写死的参数：
/// - 同时存活 **≤ 6**（`kMaxPoolInstances`），超出按 LRU 回收最久未用的**空闲**实例，
///   回收前先跑落盘钩子（store / Cookie 罐）；
/// - **懒启动**：首次 acquire 才创建；同源并发调用排队等同一个创建 future，不并发创建；
/// - **空闲 5 min** 回收；
/// - 软线 **250 MB**：只提前回收空闲实例，不阻塞新调用；
/// - 硬线 **350 MB**：不再新开实例，排队等内存回落到线下（`SPEC.md` 5.2「宁可排队不可崩」），
///   等满 `hardLimitWait` 仍无空间才报 `E_BLOCKED`，并写日志。
library;

import 'dart:async';

import 'package:park_protocol/park_protocol.dart';

import 'clock.dart';
import 'engine.dart';
import 'memory.dart';

/// 实例被销毁的原因（落盘钩子与日志都用它区分）。
enum EvictionReason {
  /// 池满，按 LRU 淘汰。
  lru('lru'),

  /// 空闲超时（5 min）。
  idle('idle'),

  /// 软线内存压力。
  softLimit('softLimit'),

  /// 硬线内存压力。
  hardLimit('hardLimit'),

  /// 单次调用超时（`E_TIMEOUT` 后回收）。
  timeout('timeout'),

  /// 调用方主动丢弃（如引擎进入不可用状态）。
  discard('discard'),

  /// 宿主关闭。
  shutdown('shutdown');

  const EvictionReason(this.wire);

  final String wire;
}

/// 销毁实例**之前**执行的钩子：落盘该源的 `store` 与 Cookie 罐（`SPEC.md` 5.2）。
typedef PoolEvictionHook = Future<void> Function(
  SourcePackage pkg,
  EvictionReason reason,
);

/// 池内实例条目。
class _PoolEntry {
  _PoolEntry({
    required this.pkg,
    required this.instance,
    required this.createdAt,
    required this.lastUsedAt,
  });

  final SourcePackage pkg;
  final EngineInstance instance;
  final DateTime createdAt;

  DateTime lastUsedAt;

  /// 正在使用该实例的调用数（>0 即「忙」，不可回收）。
  int inflight = 0;

  bool disposed = false;

  String get sourceId => pkg.sourceId;
}

/// 一次 acquire 的租约。必须 [release] 或 [discard] 一次。
class PooledInstance {
  PooledInstance._(this._pool, this._entry);

  final InstancePool _pool;
  final _PoolEntry _entry;
  bool _settled = false;

  EngineInstance get instance => _entry.instance;
  SourcePackage get package => _entry.pkg;
  String get sourceId => _entry.sourceId;

  /// 归还实例（调用结束）。
  void release() {
    if (_settled) return;
    _settled = true;
    _pool._release(_entry);
  }

  /// 丢弃实例（超时/故障）：不归还，直接销毁，销毁前仍走落盘钩子。
  void discard({EvictionReason reason = EvictionReason.discard}) {
    if (_settled) return;
    _settled = true;
    unawaited(_pool._evict(_entry, reason));
  }
}

/// 池快照（诊断用）。
class PoolStats {
  const PoolStats({
    required this.liveInstances,
    required this.busyInstances,
    required this.creating,
  });

  final int liveInstances;
  final int busyInstances;
  final int creating;

  @override
  String toString() =>
      'PoolStats(live=$liveInstances, busy=$busyInstances, creating=$creating)';
}

/// 「6 个存活实例、LRU、空闲回收、软硬线」的实现。
class InstancePool {
  InstancePool({
    required EngineFactory factory,
    required Clock clock,
    MemoryProbe probe = const ZeroMemoryProbe(),
    this.maxInstances = kMaxPoolInstances,
    this.idleTimeout = kPoolIdleTimeout,
    this.softLimitBytes = kPoolSoftLimitBytes,
    this.hardLimitBytes = kPoolHardLimitBytes,
    this.hardLimitWait = const Duration(seconds: 60),
    this.acquireTimeout = const Duration(seconds: 60),
    List<PoolEvictionHook> hooks = const <PoolEvictionHook>[],
    Duration? sweepInterval = const Duration(seconds: 30),
    Duration pollInterval = const Duration(milliseconds: 200),
    void Function(String message)? log,
  })  : _factory = factory,
        _clock = clock,
        _probe = probe,
        _hooks = List<PoolEvictionHook>.unmodifiable(hooks),
        _pollInterval = pollInterval,
        _log = log {
    if (sweepInterval != null && sweepInterval > Duration.zero) {
      _sweeper = Timer.periodic(sweepInterval, (Timer _) {
        unawaited(sweepIdle());
      });
    }
  }

  final EngineFactory _factory;
  final Clock _clock;
  final MemoryProbe _probe;
  final List<PoolEvictionHook> _hooks;
  final Duration _pollInterval;
  final void Function(String message)? _log;

  /// 同时存活实例上限（写死 6，测试可调小）。
  final int maxInstances;

  /// 空闲多久回收。
  final Duration idleTimeout;

  final int softLimitBytes;
  final int hardLimitBytes;

  /// 硬线排队的最长等待。
  final Duration hardLimitWait;

  /// 池满时排队 acquire 的最长等待。
  final Duration acquireTimeout;

  final Map<String, _PoolEntry> _live = <String, _PoolEntry>{};
  final Map<String, Future<_PoolEntry>> _creating = <String, Future<_PoolEntry>>{};
  final List<Completer<void>> _capacityWaiters = <Completer<void>>[];

  Timer? _sweeper;
  bool _closed = false;

  /// 存活实例数。
  int get liveCount => _live.length;

  /// 忙的实例数。
  int get busyCount =>
      _live.values.where((_PoolEntry e) => e.inflight > 0).length;

  /// 是否已有该源的存活实例。
  bool isLive(String sourceId) => _live.containsKey(sourceId);

  /// 最近一次使用时刻（诊断用）。
  DateTime? lastUsedAt(String sourceId) => _live[sourceId]?.lastUsedAt;

  PoolStats get stats => PoolStats(
        liveInstances: _live.length,
        busyInstances: busyCount,
        creating: _creating.length,
      );

  /// 取一个实例。懒启动、同源排队、必要时 LRU 回收或等待内存回落。
  Future<PooledInstance> acquire(SourcePackage pkg) async {
    if (_closed) {
      throw ParkError(
        ErrorCode.internal,
        'instance pool is closed',
        sourceKey: pkg.sourceId,
      );
    }
    final _PoolEntry entry = await _ensureEntry(pkg);
    entry.inflight += 1;
    entry.lastUsedAt = _clock.now();
    return PooledInstance._(this, entry);
  }

  /// 便捷封装：取实例 → 用 → 无论成败都归还。
  Future<T> withInstance<T>(
    SourcePackage pkg,
    Future<T> Function(EngineInstance instance) body,
  ) async {
    final PooledInstance lease = await acquire(pkg);
    try {
      return await body(lease.instance);
    } finally {
      lease.release();
    }
  }

  /// 回收超时/空闲实例。返回本轮销毁的实例数。
  ///
  /// `now` 可显式传入，便于测试；生产由 [sweepInterval] 定时调用。
  Future<int> sweepIdle({DateTime? now}) async {
    if (_closed) return 0;
    final DateTime at = now ?? _clock.now();
    final List<_PoolEntry> victims = <_PoolEntry>[
      for (final _PoolEntry entry in _live.values.toList())
        if (entry.inflight == 0 &&
            at.difference(entry.lastUsedAt) >= idleTimeout)
          entry,
    ];
    for (final _PoolEntry entry in victims) {
      await _evict(entry, EvictionReason.idle);
    }
    if (victims.isNotEmpty) {
      _log?.call('pool: reaped ${victims.length} idle instance(s)');
    }
    return victims.length;
  }

  /// 按当前内存执行软/硬线策略（生产可定时调用；acquire 前也会跑）。
  Future<void> enforceMemoryLimits() async {
    await _reapForSoftLimit();
    await _waitForHeadroom();
  }

  /// 销毁全部实例并停止定时清扫。
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _sweeper?.cancel();
    _sweeper = null;
    final List<_PoolEntry> entries = _live.values.toList();
    for (final _PoolEntry entry in entries) {
      await _evict(entry, EvictionReason.shutdown);
    }
    _notifyCapacity();
  }

  // --- 内部：创建 ---------------------------------------------------------

  Future<_PoolEntry> _ensureEntry(SourcePackage pkg) async {
    final String sourceId = pkg.sourceId;
    final _PoolEntry? existing = _live[sourceId];
    if (existing != null && !existing.disposed) return existing;

    final Future<_PoolEntry>? pending = _creating[sourceId];
    if (pending != null) {
      // 同源并发：等同一个创建 future，绝不并发创建（`SPEC.md` 5.2 懒启动）。
      return pending;
    }
    final Future<_PoolEntry> creation = _create(pkg);
    _creating[sourceId] = creation;
    try {
      return await creation;
    } finally {
      _creating.remove(sourceId);
    }
  }

  Future<_PoolEntry> _create(SourcePackage pkg) async {
    await _makeRoom(pkg);
    await _reapForSoftLimit();
    await _waitForHeadroom(sourceId: pkg.sourceId);

    final EngineInstance instance = await _factory.create(pkg);
    final DateTime now = _clock.now();
    final _PoolEntry entry = _PoolEntry(
      pkg: pkg,
      instance: instance,
      createdAt: now,
      lastUsedAt: now,
    );
    _live[pkg.sourceId] = entry;
    _log?.call('pool: started instance for "${pkg.sourceId}" '
        '(${_live.length}/$maxInstances)');
    return entry;
  }

  Future<void> _makeRoom(SourcePackage pkg) async {
    final DateTime deadline = _clock.now().add(acquireTimeout);
    while (_live.length >= maxInstances) {
      final _PoolEntry? victim = _lruIdle();
      if (victim != null) {
        await _evict(victim, EvictionReason.lru);
        continue;
      }
      if (!_clock.now().isBefore(deadline)) {
        _log?.call('pool: all $maxInstances instances are busy; '
            'acquire for "${pkg.sourceId}" timed out');
        throw ParkError(
          ErrorCode.blocked,
          'all source instances are busy; retry later',
          sourceKey: pkg.sourceId,
        );
      }
      await _waitForCapacity();
    }
  }

  /// 软线：只回收空闲实例，直到回落到线下或没有空闲实例。**不阻塞、不报错**。
  Future<void> _reapForSoftLimit() async {
    while (true) {
      final int used = await _probe.currentBytes();
      if (used <= softLimitBytes) return;
      final _PoolEntry? victim = _lruIdle();
      if (victim == null) {
        _log?.call('pool: memory ${formatBytes(used)} above soft line but '
            'no idle instance to reap');
        return;
      }
      _log?.call('pool: memory ${formatBytes(used)} above soft line, '
          'reaping idle "${victim.sourceId}"');
      await _evict(victim, EvictionReason.softLimit);
    }
  }

  /// 硬线：不新开实例，排队等内存回落；等满 `hardLimitWait` 报 `E_BLOCKED`。
  Future<void> _waitForHeadroom({String? sourceId}) async {
    final DateTime deadline = _clock.now().add(hardLimitWait);
    bool warned = false;
    while (true) {
      final int used = await _probe.currentBytes();
      if (used <= hardLimitBytes) return;
      if (!warned) {
        warned = true;
        _log?.call('pool: memory ${formatBytes(used)} above hard line '
            '(${formatBytes(hardLimitBytes)}); not opening new instances, queueing');
      }
      final _PoolEntry? victim = _lruIdle();
      if (victim != null) {
        await _evict(victim, EvictionReason.hardLimit);
        continue;
      }
      if (!_clock.now().isBefore(deadline)) {
        _log?.call('pool: hard memory limit still exceeded after '
            '${hardLimitWait.inSeconds}s; rejecting acquire for '
            '"${sourceId ?? '-'}"');
        throw ParkError(
          ErrorCode.blocked,
          'host memory is at the hard limit; retry later',
          sourceKey: sourceId,
        );
      }
      await _clock.sleep(_pollInterval);
    }
  }

  /// 等待某个实例释放（或超时轮询一次）。
  Future<void> _waitForCapacity() async {
    final Completer<void> waiter = Completer<void>();
    _capacityWaiters.add(waiter);
    try {
      final Future<void> release = waiter.future;
      final Future<void> poll = _clock.sleep(_pollInterval);
      await Future.any<void>(<Future<void>>[release, poll]);
    } finally {
      _capacityWaiters.remove(waiter);
    }
  }

  void _notifyCapacity() {
    for (final Completer<void> waiter in List<Completer<void>>.of(_capacityWaiters)) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }

  // --- 内部：回收 ---------------------------------------------------------

  _PoolEntry? _lruIdle() {
    _PoolEntry? victim;
    for (final _PoolEntry entry in _live.values) {
      if (entry.disposed || entry.inflight > 0) continue;
      if (victim == null || entry.lastUsedAt.isBefore(victim.lastUsedAt)) {
        victim = entry;
      }
    }
    return victim;
  }

  Future<void> _evict(_PoolEntry entry, EvictionReason reason) async {
    if (entry.disposed) return;
    entry.disposed = true;
    if (identical(_live[entry.sourceId], entry)) {
      _live.remove(entry.sourceId);
    }
    // 先落盘，后销毁（`SPEC.md` 5.2：回收前先落盘 Cookie 罐与 store）。
    for (final PoolEvictionHook hook in _hooks) {
      try {
        await hook(entry.pkg, reason);
      } catch (error) {
        _log?.call('pool: eviction hook failed for "${entry.sourceId}": $error');
      }
    }
    try {
      await entry.instance.dispose();
    } catch (error) {
      _log?.call('pool: dispose failed for "${entry.sourceId}": $error');
    }
    _log?.call('pool: disposed "${entry.sourceId}" (${reason.wire})');
    _notifyCapacity();
  }

  void _release(_PoolEntry entry) {
    if (entry.inflight > 0) entry.inflight -= 1;
    entry.lastUsedAt = _clock.now();
    _notifyCapacity();
  }
}

/// 契约里的简写名（`docs/contracts/p1-api.md` §5.2 写作 `Pool`）。
typedef Pool = InstancePool;
