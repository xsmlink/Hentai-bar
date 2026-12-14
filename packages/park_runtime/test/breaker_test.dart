import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

void main() {
  group('Breaker', () {
    test('10 分钟窗口内 5 次失败打开；打开后 10 分钟内拒绝', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);
      final ParkError failure = ParkError(ErrorCode.internal, '引擎崩了');

      for (int i = 0; i < 4; i++) {
        breaker.fail('src', failure);
        clock.advance(const Duration(minutes: 1));
      }
      expect(breaker.isOpen('src'), isFalse, reason: '4 次还不到阈值');

      breaker.fail('src', failure);
      expect(breaker.isOpen('src'), isTrue, reason: '第 5 次打开');
      final BreakerSnapshot snapshot = breaker.state('src');
      expect(snapshot.status, BreakerStatus.open);
      expect(snapshot.isOpen, isTrue);
      expect(snapshot.failures, greaterThanOrEqualTo(5));
      expect(snapshot.openedAt, isNotNull);
      expect(
        snapshot.cooldownRemaining,
        lessThanOrEqualTo(kBreakerCooldown),
      );

      clock.advance(const Duration(minutes: 9));
      expect(breaker.isOpen('src'), isTrue, reason: '冷却 10 分钟内一直拒绝');
    });

    test('冷却到点自动放行', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);
      for (int i = 0; i < 5; i++) {
        breaker.fail('src', ParkError(ErrorCode.timeout, '超时'));
      }
      expect(breaker.isOpen('src'), isTrue);

      clock.advance(const Duration(minutes: 10, seconds: 1));
      expect(breaker.isOpen('src'), isFalse);
      expect(breaker.state('src').status, BreakerStatus.closed);
      expect(breaker.state('src').failures, 0, reason: '重新计数');
    });

    test('窗口外的历史失败被丢弃，凑不满 5 次不打开', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);

      breaker.fail('src', ParkError(ErrorCode.internal, 'x'));
      clock.advance(const Duration(minutes: 10, seconds: 1));
      for (int i = 0; i < 4; i++) {
        breaker.fail('src', ParkError(ErrorCode.internal, 'x'));
        clock.advance(const Duration(seconds: 1));
      }
      expect(breaker.isOpen('src'), isFalse, reason: '只剩窗口内 4 次');
    });

    test('成功后清零窗口', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);
      for (int i = 0; i < 4; i++) {
        breaker.fail('src', ParkError(ErrorCode.network, 'x'));
      }
      breaker.success('src');
      expect(breaker.state('src').failures, 0);

      for (int i = 0; i < 4; i++) {
        breaker.fail('src', ParkError(ErrorCode.network, 'x'));
      }
      expect(breaker.isOpen('src'), isFalse, reason: '清窗后重新数 4 次');
    });

    test('E_NOTFOUND / E_LIMIT 这类码不计入熔断', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);
      for (int i = 0; i < 10; i++) {
        breaker.fail('src', ParkError(ErrorCode.notfound, '没这作品'));
        breaker.fail('src', ParkError(ErrorCode.limit, '超限'));
      }
      expect(breaker.isOpen('src'), isFalse);
      expect(breaker.state('src').failures, 0);
    });

    test('每源独立', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(clock: clock);
      for (int i = 0; i < 5; i++) {
        breaker.fail('a', ParkError(ErrorCode.internal, 'x'));
      }
      expect(breaker.isOpen('a'), isTrue);
      expect(breaker.isOpen('b'), isFalse);
    });

    test('允许调整阈值与窗口（测试与灰度用）', () {
      final FakeClock clock = FakeClock();
      final Breaker breaker = Breaker(
        clock: clock,
        threshold: 2,
        window: const Duration(minutes: 1),
        cooldown: const Duration(minutes: 2),
      );
      breaker.fail('src', ParkError(ErrorCode.internal, 'x'));
      breaker.fail('src', ParkError(ErrorCode.internal, 'x'));
      expect(breaker.isOpen('src'), isTrue);
      clock.advance(const Duration(minutes: 2, seconds: 1));
      expect(breaker.isOpen('src'), isFalse);
    });
  });
}
