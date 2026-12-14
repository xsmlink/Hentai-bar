import 'dart:async';
import 'dart:io' show HttpDate;

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

void main() {
  group('RateLimiter 同域并发', () {
    test('并发峰值 ≤4，超出的排队不丢弃', () async {
      final FakeClock clock = FakeClock();
      final RateLimiter limiter = RateLimiter(clock: clock);
      final Completer<void> gate = Completer<void>();
      final List<Future<void>> pending = <Future<void>>[
        for (int i = 0; i < 6; i++)
          limiter.run<void>(
            host: 'example.com',
            concurrency: kMaxConcurrencyPerHost,
            minInterval: kMinIntervalPerHost,
            body: () => gate.future,
          ),
      ];

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(limiter.activeFor('example.com'), 4);
      expect(limiter.peakFor('example.com'), 4);

      gate.complete();
      await Future.wait<void>(pending);
      expect(limiter.activeFor('example.com'), 0);
      expect(limiter.peakFor('example.com'), 4, reason: '峰值没有超过 4');
    });

    test('插件声明更保守时取小：并发 2', () async {
      final FakeClock clock = FakeClock();
      final RateLimiter limiter = RateLimiter(clock: clock);
      final Completer<void> gate = Completer<void>();
      final List<Future<void>> pending = <Future<void>>[
        for (int i = 0; i < 5; i++)
          limiter.run<void>(
            host: 'example.com',
            concurrency: 2,
            minInterval: kMinIntervalPerHost,
            body: () => gate.future,
          ),
      ];

      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(limiter.peakFor('example.com'), 2);
      gate.complete();
      await Future.wait<void>(pending);
    });

    test('不同域互不影响', () async {
      final FakeClock clock = FakeClock();
      final RateLimiter limiter = RateLimiter(clock: clock);
      final Completer<void> gate = Completer<void>();
      final List<Future<void>> pending = <Future<void>>[
        for (final String host in <String>['a.example', 'b.example'])
          for (int i = 0; i < 4; i++)
            limiter.run<void>(
              host: host,
              concurrency: 4,
              minInterval: kMinIntervalPerHost,
              body: () => gate.future,
            ),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(limiter.peakFor('a.example'), 4);
      expect(limiter.peakFor('b.example'), 4);
      gate.complete();
      await Future.wait<void>(pending);
    });
  });

  group('RateLimiter 最小间隔', () {
    test('同域两次请求间隔 ≥150 ms（假时钟断言起始时刻）', () async {
      final FakeClock clock = FakeClock();
      final RateLimiter limiter = RateLimiter(clock: clock);
      for (int i = 0; i < 3; i++) {
        await limiter.run<void>(
          host: 'example.com',
          concurrency: kMaxConcurrencyPerHost,
          minInterval: Duration.zero,
          body: () async {},
        );
      }
      final List<DateTime> starts = limiter.startsFor('example.com');
      expect(starts.length, 3);
      for (int i = 1; i < starts.length; i++) {
        final Duration gap = starts[i].difference(starts[i - 1]);
        expect(
          gap,
          greaterThanOrEqualTo(kMinIntervalPerHost),
          reason: '第 $i 次请求与上一次间隔 $gap',
        );
      }
    });

    test('插件把间隔调大时取大（300 ms）', () async {
      final FakeClock clock = FakeClock();
      final RateLimiter limiter = RateLimiter(clock: clock);
      for (int i = 0; i < 2; i++) {
        await limiter.run<void>(
          host: 'example.com',
          concurrency: 4,
          minInterval: const Duration(milliseconds: 300),
          body: () async {},
        );
      }
      final List<DateTime> starts = limiter.startsFor('example.com');
      expect(
        starts[1].difference(starts[0]),
        greaterThanOrEqualTo(const Duration(milliseconds: 300)),
      );
    });
  });

  group('Retry-After 解析', () {
    final DateTime now = DateTime.utc(2026, 1, 1, 12);

    test('秒数', () {
      expect(parseRetryAfter('2', now: now), const Duration(seconds: 2));
      expect(parseRetryAfter('0', now: now), Duration.zero);
      expect(parseRetryAfter('-5', now: now), Duration.zero);
      expect(parseRetryAfter(' 7 ', now: now), const Duration(seconds: 7));
    });

    test('HTTP 日期', () {
      final DateTime at = now.add(const Duration(seconds: 5));
      final String header = HttpDate.format(at);
      expect(parseRetryAfter(header, now: now), const Duration(seconds: 5));
    });

    test('过去的时间按 0 处理', () {
      final DateTime at = now.subtract(const Duration(seconds: 30));
      expect(parseRetryAfter(HttpDate.format(at), now: now), Duration.zero);
    });

    test('无法解析返回 null；过长被截断到 10 s', () {
      expect(parseRetryAfter('soon', now: now), isNull);
      expect(parseRetryAfter('', now: now), isNull);
      expect(parseRetryAfter(null, now: now), isNull);
      expect(parseRetryAfter('3600', now: now), kMaxRetryAfterWait);
    });

    test('指数退避 1s → 3s → 9s，之后停在 9s', () {
      expect(
        blockedRetryDelay(retryAfterHeader: null, now: now, attempt: 0),
        const Duration(seconds: 1),
      );
      expect(
        blockedRetryDelay(retryAfterHeader: null, now: now, attempt: 1),
        const Duration(seconds: 3),
      );
      expect(
        blockedRetryDelay(retryAfterHeader: null, now: now, attempt: 2),
        const Duration(seconds: 9),
      );
      expect(
        blockedRetryDelay(retryAfterHeader: null, now: now, attempt: 9),
        const Duration(seconds: 9),
      );
    });

    test('有 Retry-After 时优先用它', () {
      expect(
        blockedRetryDelay(retryAfterHeader: '4', now: now, attempt: 2),
        const Duration(seconds: 4),
      );
    });
  });

  test('状态码判据', () {
    expect(isBlockedStatus(429), isTrue);
    expect(isBlockedStatus(503), isTrue);
    expect(isBlockedStatus(500), isFalse);
    expect(isRetriableServerError(500), isTrue);
    expect(isRetriableServerError(502), isTrue);
    expect(isRetriableServerError(503), isFalse, reason: '503 走 Retry-After 分支');
    expect(isRetriableServerError(501), isTrue);
  });
}
