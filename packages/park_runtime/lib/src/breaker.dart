/// 源熔断器（`SPEC.md` 5.2 / 5.4）。
///
/// 规则写死：**10 分钟滑动窗口内 5 次失败 → 打开 10 分钟**；打开期间 `invoke` 直接
/// `E_BLOCKED`；成功一次清零；`state(sourceId)` 给源管理页读。
///
/// 时钟可注入，单测可快进。
library;

import 'package:park_protocol/park_protocol.dart';

import 'clock.dart';

/// 熔断器状态（源管理页只读）。
enum BreakerStatus {
  /// 正常放行。
  closed('closed'),

  /// 打开：冷却期内一律拒绝。
  open('open');

  const BreakerStatus(this.wire);

  /// 对 UI 友好的字符串。
  final String wire;
}

/// 某个源的熔断快照，供源管理页展示（`SPEC.md` 5.2「源管理页标红」）。
class BreakerSnapshot {
  const BreakerSnapshot({
    required this.sourceId,
    required this.status,
    required this.failures,
    required this.openedAt,
    required this.cooldownRemaining,
  });

  final String sourceId;
  final BreakerStatus status;

  /// 当前窗口内的失败次数。
  final int failures;

  /// 本次打开的时刻；关闭时为 `null`。
  final DateTime? openedAt;

  /// 冷却剩余时间；关闭时为 `null`。
  final Duration? cooldownRemaining;

  /// 源管理页标红用。
  bool get isOpen => status == BreakerStatus.open;

  @override
  String toString() =>
      'BreakerSnapshot($sourceId, ${status.wire}, failures=$failures)';
}

/// 单个源的失败记录。
class _BreakerEntry {
  final List<DateTime> failures = <DateTime>[];
  DateTime? openedAt;
}

/// 每源独立的滑动窗口熔断器。
class Breaker {
  Breaker({
    required Clock clock,
    this.threshold = kBreakerFailureThreshold,
    this.window = kBreakerWindow,
    this.cooldown = kBreakerCooldown,
    void Function(String message)? log,
  })  : _clock = clock,
        _log = log;

  final Clock _clock;

  /// 窗口内失败多少次打开。
  final int threshold;

  /// 统计窗口。
  final Duration window;

  /// 打开后冷却时长。
  final Duration cooldown;

  final void Function(String message)? _log;

  final Map<String, _BreakerEntry> _entries = <String, _BreakerEntry>{};

  /// 是否打开。冷却到点会自动关闭（回到 `closed` 并清空记录）。
  bool isOpen(String sourceId) {
    final _BreakerEntry? entry = _entries[sourceId];
    if (entry == null) return false;
    final DateTime? openedAt = entry.openedAt;
    if (openedAt == null) return false;
    if (_clock.now().difference(openedAt) < cooldown) return true;
    _reset(entry);
    _log?.call('breaker: "$sourceId" cooldown elapsed, closing');
    return false;
  }

  /// 放行判断（语义同 `!isOpen`）。
  bool allow(String sourceId) => !isOpen(sourceId);

  /// 记一次失败。窗口内的失败数达到阈值即打开。
  ///
  /// 传入的错误若是 [ParkError]，只有 `countsTowardBreaker` 的码才算（协议 4.4：
  /// `E_NOTFOUND` / `E_LIMIT` / `E_HOST` / `E_UNSUPPORTED` / `E_AUTH` 不算源自身故障）。
  void fail(String sourceId, [Object? error]) {
    if (error is ParkError && !error.countsTowardBreaker) return;
    final _BreakerEntry entry = _entries.putIfAbsent(sourceId, _BreakerEntry.new);
    final DateTime now = _clock.now();
    _prune(entry, now);
    entry.failures.add(now);
    if (entry.openedAt == null && entry.failures.length >= threshold) {
      entry.openedAt = now;
      _log?.call(
        'breaker: "$sourceId" opened after ${entry.failures.length} failures '
        'in ${window.inMinutes} min',
      );
    }
  }

  /// 记一次成功：清零窗口与打开状态。
  void success(String sourceId) {
    final _BreakerEntry? entry = _entries[sourceId];
    if (entry == null) return;
    _reset(entry);
  }

  /// 源管理页读的状态。
  BreakerSnapshot state(String sourceId) {
    final bool open = isOpen(sourceId);
    final _BreakerEntry? entry = _entries[sourceId];
    final DateTime? openedAt = entry?.openedAt;
    Duration? remaining;
    if (open && openedAt != null) {
      final Duration elapsed = _clock.now().difference(openedAt);
      remaining = elapsed >= cooldown ? Duration.zero : cooldown - elapsed;
    }
    return BreakerSnapshot(
      sourceId: sourceId,
      status: open ? BreakerStatus.open : BreakerStatus.closed,
      failures: entry?.failures.length ?? 0,
      openedAt: open ? openedAt : null,
      cooldownRemaining: remaining,
    );
  }

  /// 手动复位（卸载源、用户点「重试」时用）。
  void reset(String sourceId) {
    final _BreakerEntry? entry = _entries.remove(sourceId);
    if (entry != null) _reset(entry);
  }

  void _prune(_BreakerEntry entry, DateTime now) {
    entry.failures.removeWhere((DateTime at) => now.difference(at) >= window);
  }

  void _reset(_BreakerEntry entry) {
    entry.failures.clear();
    entry.openedAt = null;
  }
}
