/// 域名切换 + 「当前域」偏好（`SPEC.md` 7.2 / 5.3）。
///
/// 规格原文（7.2）：**「域名切换 ｜ 连续 3 次失败 ｜ 按 manifest `hosts` 顺序尝试下一个，
/// 成功后写本地偏好的『当前域』，不改插件文件。」**
///
/// 因此这里有两件事，且**都发生在宿主侧**：
///
/// 1. [`HostPreference`]：每源的「当前域」。它**不是**插件可见的 `SourceStore`
///    （`SPEC.md` 5.3 的 KV 命名空间属于插件，插件能读写；而当前域是宿主的
///    排障/容灾状态，插件既看不到也不该依赖）。落盘走可选的
///    [`HostPreferencePersistence`]（宿主存储层实现），默认只存内存。
/// 2. [`HostRotator`]：按 manifest `hosts` 的**顺序**维护「下一个候选」，并在计数
///    达到阈值时把「当前域」推到下一个。
///
/// 计数口径（本包取定，登记在 `packages/park_runtime/README.md`）：
///
/// - 只统计**传输类**失败：`E_NETWORK` / `E_TIMEOUT`——它们才代表「这个域不通」。
/// - `E_BLOCKED` / `E_HOST` / `E_AUTH` / `E_PARSE` / `E_LIMIT` **不计数**：403 是源拒绝、
///   401 是没登录、`E_HOST` 是插件写错域名、`E_PARSE`/`E_LIMIT` 是数据问题，
///   换域一个也解决不了，计进去只会把能用的一域也换掉。
/// - 同一 `(sourceId, host)` 连续 [kHostFailureThreshold] 次 → 切到 `hosts` 里的下一个，
///   该域计数清零；**任意一次成功清零该源的全部计数**。
/// - `hosts` 全表轮完仍失败 → **停在该域，不绕回第一域**（每轮最多走完列表一遍），
///   只记一条日志。绕回会让「源真挂了」变成无限轮转，把 30 s 调用预算烧光。
library;

import 'package:park_protocol/park_protocol.dart';

/// 连续失败多少次切域（`SPEC.md` 7.2 的「连续 3 次」）。
const int kHostFailureThreshold = 3;

/// 计入「该域不可用」的错误码（只认传输类）。
const Set<ErrorCode> kHostFailureCodes = <ErrorCode>{
  ErrorCode.network,
  ErrorCode.timeout,
};

/// 宿主侧的「当前域」落盘接口（可选）。
///
/// 生产由存储层实现（如 drift 一张 `source_host_pref` 表）；不传则只存内存，
/// 进程重启回到 `hosts.first`——这是安全的退化：偏好永远只是**提速**，
/// 正确性由 `hosts` 白名单保证。
abstract interface class HostPreferencePersistence {
  /// 读该源上次写入的当前域；没有返回 `null`。
  Future<String?> load(String sourceId);

  /// 写该源的当前域。
  Future<void> save(String sourceId, String host);
}

/// 内存落盘（测试与「不落盘」场景用；同一实例可在多个桥之间共享）。
class MemoryHostPreferencePersistence implements HostPreferencePersistence {
  final Map<String, String> _saved = <String, String>{};

  /// `load` / `save` 命中次数（测试断言用）。
  int loadCount = 0;
  int saveCount = 0;

  @override
  Future<String?> load(String sourceId) async {
    loadCount += 1;
    return _saved[sourceId];
  }

  @override
  Future<void> save(String sourceId, String host) async {
    saveCount += 1;
    _saved[sourceId] = host;
  }

  /// 已落盘的当前域（诊断/测试用）。
  String? peek(String sourceId) => _saved[sourceId];

  /// 已落盘的源 id。
  Iterable<String> get savedSources => _saved.keys;
}

/// 每源「当前域」。
abstract interface class HostPreference {
  /// 该源当前域；从未切换过返回 `null`（此时用 `hosts.first`）。
  String? current(String sourceId);

  /// 写该源当前域（内存立即生效，落盘尽力而为）。
  Future<void> setCurrent(String sourceId, String host);

  /// 从落盘后端补一次（幂等；桥在每次 `fetch` 前调用）。
  Future<void> hydrate(String sourceId);

  /// 清掉该源的当前域（卸载源时用，`SPEC.md` 5.3）。
  void clear(String sourceId);
}

/// 内存实现：`current` 同步可读，`setCurrent` 先改内存再尽力落盘。
class MemoryHostPreference implements HostPreference {
  MemoryHostPreference({HostPreferencePersistence? persistence})
      : _persistence = persistence;

  final HostPreferencePersistence? _persistence;
  final Map<String, String> _current = <String, String>{};
  final Map<String, Future<void>> _hydration = <String, Future<void>>{};
  final Set<String> _cleared = <String>{};

  @override
  String? current(String sourceId) => _current[sourceId];

  @override
  Future<void> setCurrent(String sourceId, String host) async {
    _current[sourceId] = host;
    final HostPreferencePersistence? persistence = _persistence;
    if (persistence != null) {
      await persistence.save(sourceId, host);
    }
  }

  @override
  Future<void> hydrate(String sourceId) => _hydration.putIfAbsent(
        sourceId,
        () => _load(sourceId),
      );

  Future<void> _load(String sourceId) async {
    final HostPreferencePersistence? persistence = _persistence;
    if (persistence == null) return;
    if (_current.containsKey(sourceId) || _cleared.contains(sourceId)) return;
    final String? saved = await persistence.load(sourceId);
    if (saved == null || saved.isEmpty) return;
    // 期间若已切过域（并发 fetch），内存里的更新鲜，别被旧落盘覆盖。
    _current.putIfAbsent(sourceId, () => saved);
  }

  /// 清掉该源当前域（卸载源时用，`SPEC.md` 5.3）。
  ///
  /// 有 persistence 时顺手落一个**空串**（约定「没有偏好」，[hydrate] 会忽略），
  /// 这样新建的实例也不会把旧域读回来；落盘尽力而为，失败不影响内存已清干净。
  @override
  void clear(String sourceId) {
    _current.remove(sourceId);
    _hydration.remove(sourceId);
    _cleared.add(sourceId);
    final HostPreferencePersistence? persistence = _persistence;
    if (persistence == null) return;
    persistence.save(sourceId, '').catchError((Object _) {});
  }

  /// 当前全部偏好（诊断/测试用）。
  Map<String, String> get snapshot => Map<String, String>.unmodifiable(_current);
}

/// 按 manifest `hosts` 顺序维护「下一个候选」，并记录连续失败计数。
class HostRotator {
  HostRotator({
    HostPreference? preference,
    this.failureThreshold = kHostFailureThreshold,
    void Function(String message)? log,
  })  : preference = preference ?? MemoryHostPreference(),
        _log = log;

  /// 「当前域」偏好（宿主侧，不进插件 `store`）。
  final HostPreference preference;

  /// 连续失败阈值（默认 [kHostFailureThreshold] = 3）。
  final int failureThreshold;

  final void Function(String message)? _log;

  /// `sourceId -> host -> 连续传输类失败次数`。
  final Map<String, Map<String, int>> _failures = <String, Map<String, int>>{};

  /// 已把 `hosts` 走完一遍、仍失败的源（停在该域，不绕回）。
  final Set<String> _exhausted = <String>{};

  /// 未完成的偏好写（`recordFailure` / `recordSuccess` 是同步接口）。
  final Set<Future<void>> _pendingWrites = <Future<void>>{};

  /// 有效的「当前域」：偏好存在、且**在 `hosts` 白名单内**才算数。
  ///
  /// 返回白名单里的原始写法（大小写不敏感比对）；没有偏好或偏好已失效
  /// （manifest 换过域名、落盘残留）返回 `null` —— 调用方据此**不动原 URL**。
  String? preferredHostFor(String sourceId, List<String> hosts) {
    if (hosts.isEmpty) return null;
    final String? preferred = preference.current(sourceId);
    if (preferred == null || preferred.isEmpty) return null;
    final String needle = preferred.toLowerCase();
    for (final String candidate in hosts) {
      if (candidate.toLowerCase() == needle) return candidate;
    }
    return null;
  }

  /// 本次请求该用哪个域。
  ///
  /// 规则：有偏好且**在 `hosts` 白名单内** → 用偏好（返回白名单里的原始写法，
  /// 大小写不敏感比对）；否则用 `hosts.first`。`hosts` 为空返回空串（manifest
  /// 校验要求非空，这里只是防御）。
  String hostFor(String sourceId, List<String> hosts) =>
      preferredHostFor(sourceId, hosts) ??
      (hosts.isEmpty ? '' : hosts.first);

  /// 该 `(sourceId, host)` 的连续失败次数。
  int failuresFor(String sourceId, String host) =>
      _failures[sourceId]?[host.toLowerCase()] ?? 0;

  /// 该源是否已把 `hosts` 走完一遍仍失败。
  bool isExhausted(String sourceId) => _exhausted.contains(sourceId);

  /// 记录一次失败（同步；落盘在后台完成，用 [flushPending] 等）。
  ///
  /// [code] 不在 [kHostFailureCodes] 内时**完全不计**（也不清零——它不是成功）。
  void recordFailure(
    String sourceId,
    String host,
    ErrorCode code,
    List<String> hosts,
  ) {
    if (!kHostFailureCodes.contains(code)) return;
    if (hosts.isEmpty) return;
    final String key = host.toLowerCase();
    final Map<String, int> counts =
        _failures.putIfAbsent(sourceId, () => <String, int>{});
    final int next = (counts[key] ?? 0) + 1;
    counts[key] = next;
    if (next < failureThreshold) return;
    counts[key] = 0;
    _rotate(sourceId, key, hosts);
  }

  /// 记录一次成功：该源全部计数清零（`SPEC.md` 7.2「成功后写本地偏好」）。
  void recordSuccess(String sourceId, [String? host]) {
    _failures.remove(sourceId);
    _exhausted.remove(sourceId);
  }

  /// 补一次落盘偏好（桥在 fetch 前调用；幂等）。
  Future<void> hydrate(String sourceId) => preference.hydrate(sourceId);

  /// 等所有已发起的偏好写完成。
  Future<void> flushPending() async {
    while (_pendingWrites.isNotEmpty) {
      await Future.wait<void>(_pendingWrites.toList());
    }
  }

  /// 诊断快照：`sourceId -> host -> 连续失败次数`。
  Map<String, Map<String, int>> get failureSnapshot =>
      <String, Map<String, int>>{
        for (final MapEntry<String, Map<String, int>> entry in _failures.entries)
          entry.key: Map<String, int>.unmodifiable(entry.value),
      };

  void _rotate(String sourceId, String key, List<String> hosts) {
    final int index = hosts.indexWhere(
      (String host) => host.toLowerCase() == key,
    );
    if (index < 0) return; // 不在白名单：不切（也不会把请求发到外面去）
    final int nextIndex = index + 1;
    if (nextIndex >= hosts.length) {
      // 全表轮完仍失败：停在该域，不绕回第一域（避免无限轮转）。
      if (_exhausted.add(sourceId)) {
        _log?.call(
          'host rotation: "$key" is the last candidate in hosts '
          '(${hosts.join(" → ")}); staying put',
        );
      }
      return;
    }
    final String nextHost = hosts[nextIndex];
    _exhausted.remove(sourceId);
    _log?.call(
      'host rotation: "$key" -> "$nextHost" after $failureThreshold '
      'consecutive transport failures',
    );
    _track(_persist(sourceId, nextHost));
  }

  void _track(Future<void> write) {
    _pendingWrites.add(write);
    write.whenComplete(() => _pendingWrites.remove(write));
  }

  Future<void> _persist(String sourceId, String host) async {
    try {
      await preference.setCurrent(sourceId, host);
    } on Object catch (error) {
      // 落盘失败不回滚内存里的切换：本轮已经按新域发请求，下次启动重试即可。
      _log?.call('host rotation: persisting "$host" for "$sourceId" failed: $error');
    }
  }
}
