/// 按契约把桥、池、熔断器、`RuntimeHost` 装成一套（避免各处漏接池的落盘钩子）。
library;

import 'package:park_protocol/park_protocol.dart';

import 'breaker.dart';
import 'bridge.dart';
import 'clock.dart';
import 'engine.dart';
import 'host.dart';
import 'host_rotation.dart';
import 'http.dart';
import 'memory.dart';
import 'pool.dart';
import 'registry.dart';
import 'store.dart';
import 'cookie_jar.dart';

/// 一套装配好的运行时。
class ParkRuntime {
  ParkRuntime._({
    required this.registry,
    required this.bridge,
    required this.pool,
    required this.breaker,
    required this.host,
  });

  /// 标准装配：**池的每一条回收路径都会先 `bridge.flush(sourceId)`**，
  /// 把该源的 `store` 与 Cookie 罐落盘，再销毁实例（`SPEC.md` 5.2）。
  factory ParkRuntime.standard({
    required EngineFactory factory,
    required SourceRegistry registry,
    Clock clock = const SystemClock(),
    MemoryProbe probe = const ZeroMemoryProbe(),
    HttpTransport? transport,
    AuthLauncher? authLauncher,
    StorePersistence? storePersistence,
    CookiePersistence? cookiePersistence,
    HostPreferencePersistence? hostPreferencePersistence,
    Duration invokeTimeout = kInvokeTimeout,
    Duration? sweepInterval = const Duration(seconds: 30),
    void Function(String message)? log,
  }) {
    final SourceBridge bridge = SourceBridge(
      clock: clock,
      transport: transport,
      authLauncher: authLauncher,
      storePersistence: storePersistence,
      cookiePersistence: cookiePersistence,
      hostPreferencePersistence: hostPreferencePersistence,
      log: log,
    );
    final InstancePool pool = InstancePool(
      factory: factory,
      clock: clock,
      probe: probe,
      sweepInterval: sweepInterval,
      hooks: <PoolEvictionHook>[
        (SourcePackage pkg, EvictionReason reason) async {
          await bridge.flush(pkg.sourceId);
        },
      ],
      log: log,
    );
    final Breaker breaker = Breaker(clock: clock, log: log);
    final RuntimeHost host = RuntimeHost(
      factory: factory,
      registry: registry,
      bridge: bridge,
      pool: pool,
      breaker: breaker,
      invokeTimeout: invokeTimeout,
      clock: clock,
      log: log,
    );
    return ParkRuntime._(
      registry: registry,
      bridge: bridge,
      pool: pool,
      breaker: breaker,
      host: host,
    );
  }

  final SourceRegistry registry;
  final SourceBridge bridge;
  final InstancePool pool;
  final Breaker breaker;
  final RuntimeHost host;

  /// 关池 + 关桥（退出应用 / 换源时）。
  Future<void> shutdown() => host.shutdown();
}
