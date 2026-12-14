/// 可注入时钟（`SPEC.md` 5.2 / 7.2）。
///
/// 运行时里所有与时间有关的判断都走这里：空闲回收、熔断窗口、限速间隔、请求与调用
/// 超时。**禁止直接读系统时钟**——那会让单测依赖真实墙钟，必然 flaky。
library;

/// 宿主时钟抽象。
abstract interface class Clock {
  /// 当前时刻。
  DateTime now();

  /// 等待一段时间。真实实现是 `Future.delayed`，测试实现推进虚拟时钟后立即返回。
  Future<void> sleep(Duration duration);
}

/// 生产用时钟。
class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  Future<void> sleep(Duration duration) => Future<void>.delayed(duration);
}

/// 虚拟时钟（测试与工具用）。
///
/// [sleep] 会先把 [now] 推进 `duration`（并记录到 [sleeps]），再在一个事件循环轮次后
/// 完成——这样「超时竞速」里真实的完成可以抢先，纯挂起的 future 则稳定判成超时。
class FakeClock implements Clock {
  FakeClock([DateTime? start]) : _now = start ?? DateTime.utc(2026, 1, 1);

  DateTime _now;

  /// 已发生的 sleep 记录（按调用顺序）。
  final List<Duration> sleeps = <Duration>[];

  @override
  DateTime now() => _now;

  @override
  Future<void> sleep(Duration duration) {
    sleeps.add(duration);
    _now = _now.add(duration);
    return Future<void>.delayed(Duration.zero);
  }

  /// 手动快进（不产生 sleep 记录）。
  void advance(Duration duration) {
    _now = _now.add(duration);
  }

  /// 直接设置时刻。
  void set(DateTime instant) {
    _now = instant;
  }
}
