/// 礼貌限速与重试（`SPEC.md` 7.2）。
///
/// - 同域并发 **≤ 4**（取小：插件 `rateLimit.concurrency` 与宿主默认值）；
/// - 同域最小间隔 **150 ms**（取大：插件 `rateLimit.minIntervalMs` 与宿主默认值）；
/// - 429 / 503 读 `Retry-After`（秒或 HTTP 日期），无头则指数退避 1s → 3s → 9s，最多 3 次；
/// - 5xx 重试 1 次（间隔 1 s），仍失败报 `E_NETWORK`。
///
/// 全部时间走注入 [Clock]，单测可快进。
library;

import 'dart:async';
import 'dart:io' show HttpDate, HttpException;

import 'package:park_protocol/park_protocol.dart';

import 'clock.dart';

/// 429 / 503 无 `Retry-After` 时的指数退避序列。
const List<Duration> kBlockedBackoff = <Duration>[
  Duration(seconds: 1),
  Duration(seconds: 3),
  Duration(seconds: 9),
];

/// 429 / 503 最多重试次数。
const int kMaxBlockedRetries = 3;

/// 5xx 重试间隔。
const Duration kServerErrorRetryDelay = Duration(seconds: 1);

/// 5xx 重试次数。
const int kServerErrorRetries = 1;

/// `Retry-After` 的等待上限。
///
/// `SPEC.md` 只要求「尊重 `Retry-After`」，没给上限；单次调用总预算 30 s、单请求
/// 15 s，真按服务器说的等一小时会让整个调用超时。取 10 s 为保守默认值，
/// 登记在 `packages/park_runtime/README.md` 的「待确认清单」。
const Duration kMaxRetryAfterWait = Duration(seconds: 10);

/// 解析 `Retry-After`：支持「秒数」与「HTTP 日期」两种写法（RFC 7231）。
///
/// 无法解析返回 `null`（调用方据此走指数退避）。结果不小于零，且被
/// [kMaxRetryAfterWait] 截断。
Duration? parseRetryAfter(String? value, {required DateTime now}) {
  if (value == null) return null;
  final String text = value.trim();
  if (text.isEmpty) return null;

  Duration? wait;
  final int? seconds = int.tryParse(text);
  if (seconds != null) {
    wait = Duration(seconds: seconds < 0 ? 0 : seconds);
  } else {
    try {
      final DateTime at = HttpDate.parse(text);
      wait = at.difference(now);
    } on FormatException {
      return null;
    } on HttpException {
      // `HttpDate.parse` 对非法日期抛 HttpException（不是 FormatException）。
      return null;
    }
  }
  if (wait.isNegative) return Duration.zero;
  return wait > kMaxRetryAfterWait ? kMaxRetryAfterWait : wait;
}

/// 某次 429 / 503 之后该等多久：优先 `Retry-After`，否则按第几次重试取退避值。
Duration blockedRetryDelay({
  required String? retryAfterHeader,
  required DateTime now,
  required int attempt,
}) {
  final Duration? fromHeader = parseRetryAfter(retryAfterHeader, now: now);
  if (fromHeader != null) return fromHeader;
  final int index = attempt < 0 ? 0 : attempt;
  if (index < kBlockedBackoff.length) return kBlockedBackoff[index];
  return kBlockedBackoff.last;
}

/// 单个域名的限速槽。
class _HostSlot {
  int active = 0;
  int peak = 0;
  DateTime? nextStartAt;
  final List<DateTime> starts = <DateTime>[];
  final List<Completer<void>> waiters = <Completer<void>>[];
}

/// 同域并发 + 最小间隔限速器。一个桥共用一个实例（同域限速跨源生效）。
class RateLimiter {
  RateLimiter({
    required Clock clock,
    int maxConcurrency = kMaxConcurrencyPerHost,
    Duration minInterval = kMinIntervalPerHost,
    Duration pollInterval = const Duration(milliseconds: 50),
  })  : _clock = clock,
        _maxConcurrency = maxConcurrency,
        _minInterval = minInterval,
        _pollInterval = pollInterval;

  final Clock _clock;
  final int _maxConcurrency;
  final Duration _minInterval;
  final Duration _pollInterval;

  final Map<String, _HostSlot> _hosts = <String, _HostSlot>{};

  /// 执行一次受限调用。
  ///
  /// [concurrency] / [minInterval] 传插件声明值；这里按「并发取小、间隔取大」
  /// 与宿主默认值合成（`SPEC.md` 4.1：插件只能调低不能调高）。
  Future<T> run<T>({
    required String host,
    required int concurrency,
    required Duration minInterval,
    required Future<T> Function() body,
  }) async {
    final _HostSlot slot = _hosts.putIfAbsent(host, _HostSlot.new);
    final int limit = _effectiveConcurrency(concurrency);
    final Duration interval = _effectiveInterval(minInterval);
    await _acquire(slot, limit, interval);
    try {
      return await body();
    } finally {
      if (slot.active > 0) slot.active -= 1;
      _wake(slot);
    }
  }

  /// 某域当前的并发占用。
  int activeFor(String host) => _hosts[host]?.active ?? 0;

  /// 某域观测到的并发峰值（测试用）。
  int peakFor(String host) => _hosts[host]?.peak ?? 0;

  /// 某域的请求起始时刻序列（测试用）。
  List<DateTime> startsFor(String host) =>
      List<DateTime>.unmodifiable(_hosts[host]?.starts ?? const <DateTime>[]);

  int _effectiveConcurrency(int declared) {
    final int value = declared < 1 ? 1 : declared;
    return value < _maxConcurrency ? value : _maxConcurrency;
  }

  Duration _effectiveInterval(Duration declared) =>
      declared > _minInterval ? declared : _minInterval;

  Future<void> _acquire(
    _HostSlot slot,
    int limit,
    Duration interval,
  ) async {
    while (true) {
      final DateTime now = _clock.now();
      final bool slotFree = slot.active < limit;
      final DateTime? next = slot.nextStartAt;
      final bool timeFree = next == null || !now.isBefore(next);
      if (slotFree && timeFree) {
        slot.active += 1;
        if (slot.active > slot.peak) slot.peak = slot.active;
        slot.nextStartAt = now.add(interval);
        slot.starts.add(now);
        return;
      }
      if (!slotFree) {
        await _waitSlot(slot);
      } else {
        final Duration wait = next!.difference(now);
        await _clock.sleep(wait.isNegative ? Duration.zero : wait);
      }
    }
  }

  Future<void> _waitSlot(_HostSlot slot) async {
    final Completer<void> waiter = Completer<void>();
    slot.waiters.add(waiter);
    try {
      await Future.any<void>(<Future<void>>[
        waiter.future,
        _clock.sleep(_pollInterval),
      ]);
    } finally {
      slot.waiters.remove(waiter);
    }
  }

  void _wake(_HostSlot slot) {
    for (final Completer<void> waiter in List<Completer<void>>.of(slot.waiters)) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }
}

/// 重试策略常量打包（桥内部用，也便于测试断言）。
class RetryPolicy {
  const RetryPolicy({
    this.blockedRetries = kMaxBlockedRetries,
    this.serverErrorRetries = kServerErrorRetries,
    this.serverErrorDelay = kServerErrorRetryDelay,
  });

  /// 429 / 503 最多重试次数。
  final int blockedRetries;

  /// 5xx 最多重试次数。
  final int serverErrorRetries;

  /// 5xx 重试间隔。
  final Duration serverErrorDelay;

  /// 默认策略（= `SPEC.md` 7.2）。
  static const RetryPolicy standard = RetryPolicy();
}

/// 把协议里 `E_*` 的错误包装成「重试判据」的小工具，避免桥里散落魔法数字。
bool isBlockedStatus(int status) => status == 429 || status == 503;

/// 需要「重试 1 次」的服务端错误。
bool isRetriableServerError(int status) => status >= 500 && status != 503;
