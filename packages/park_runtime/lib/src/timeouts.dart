/// 与注入时钟配合的超时竞速。
///
/// 为什么不用 `Future.timeout`：它只能按真实墙钟计时，测试要等满 15/30 秒。
/// 这里把「工作 future」与「`clock.sleep(timeout)`」一起竞速，假时钟一推进就立即判超时。
library;

import 'clock.dart';

/// [raceTimeout] 的实现细节：工作 future 的结果包装（值或异常）。
final class _Outcome<T> {
  const _Outcome.value(this.value)
      : error = null,
        stack = null;

  const _Outcome.error(this.error, this.stack) : value = null;

  final T? value;
  final Object? error;
  final StackTrace? stack;
}

final class _TimeoutMarker {
  const _TimeoutMarker();
}

Future<Object?> _timeoutChannel(Clock clock, Duration timeout) async {
  await clock.sleep(timeout);
  return const _TimeoutMarker();
}

/// 让 [work] 与 [clock] 上的 [timeout] 竞速。
///
/// - [work] 先完成：返回其值，或原样抛出其异常（保留栈）。
/// - 超时先到：抛出 `onTimeout()` 构造的错误。
///
/// 落败的一方不会被取消，但它的异常已被 [onError] 吸收，不会变成未捕获异常。
Future<T> raceTimeout<T>(
  Clock clock,
  Future<T> work,
  Duration timeout, {
  required Object Function() onTimeout,
}) async {
  final Future<Object?> wrapped = work.then<Object?>(
    (T value) => _Outcome<T>.value(value),
    onError: (Object error, StackTrace stack) => _Outcome<T>.error(error, stack),
  );
  final Object? outcome = await Future.any<Object?>(<Future<Object?>>[
    wrapped,
    _timeoutChannel(clock, timeout),
  ]);
  if (outcome is _Outcome<T>) {
    final Object? error = outcome.error;
    if (error != null) {
      Error.throwWithStackTrace(error, outcome.stack ?? StackTrace.current);
    }
    return outcome.value as T;
  }
  throw onTimeout();
}
