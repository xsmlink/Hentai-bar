/// 真引擎集成测试：默认跳过，`PARK_ENGINE=1` 时启用。
///
/// 它依赖 `harness/engine.js`、`fixtures/mock-server` 与 `fixtures/plugins/*`
/// （分别由 fixtures-dev 交付），因此**不能**作为本包单测的前置条件。
///
/// 与 `srcli smoke` 的分工：smoke 是四链路 × 三媒体的验收门禁；这里是「引擎 + 桥 +
/// 池 + 熔断 + 协议校验」的最小真进程链路，用来在 CI 里守住 `docs/contracts/p1-api.md`
/// 第 3 节的 NDJSON 传输不漂移。
///
/// 注意：真实子进程**必须**用 `SystemClock`。`FakeClock.sleep()` 会立刻推进时间并返回，
/// `raceTimeout` 的计时通道会先赢，任何真引擎都会被判成 `E_TIMEOUT`（本用例曾踩过）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

void main() {
  final bool enabled = Platform.environment['PARK_ENGINE'] == '1';

  test(
    'NodeEngineFactory 真跑 feed 两页（load + invoke + bridge + 游标）',
    () async {
      final Directory repoRoot = Directory.current.parent.parent; // → 仓库根
      final String enginePath = '${repoRoot.path}/harness/engine.js';
      final String pluginDir = '${repoRoot.path}/fixtures/plugins/com.demo.comic';
      final File manifestFile = File('$pluginDir/source.json');
      if (!File(enginePath).existsSync() || !manifestFile.existsSync()) {
        markTestSkipped('harness/engine.js 或 fixture 插件不存在');
        return;
      }

      final Manifest manifest =
          ManifestParser.parse(jsonDecode(manifestFile.readAsStringSync()));
      final SourcePackage pkg = SourcePackage(
        sourceId: manifest.id,
        dir: pluginDir,
        manifest: manifest,
      );

      Process? server;
      final Clock clock = const SystemClock();
      final SourceBridge bridge = SourceBridge(clock: clock);
      final NodeEngineFactory factory = NodeEngineFactory(
        enginePath: enginePath,
        bridge: bridge,
        clock: clock,
        workingDirectory: repoRoot.path,
      );
      final InstancePool pool = InstancePool(
        factory: factory,
        clock: clock,
        hooks: <PoolEvictionHook>[
          (SourcePackage p, EvictionReason r) => bridge.flush(p.sourceId),
        ],
        sweepInterval: null,
      );
      final RuntimeHost host = RuntimeHost(
        factory: factory,
        registry: MemorySourceRegistry()..put(pkg),
        bridge: bridge,
        pool: pool,
        breaker: Breaker(clock: clock),
        clock: clock,
      );

      try {
        server = await _startMockServer(repoRoot.path);
        final String baseUrl = await _readBaseUrl(server);
        bridge.attach(pkg);
        await bridge.call(pkg.sourceId, 'store.set', <String, Object?>{
          'key': 'baseUrl',
          'value': baseUrl,
        });

        final Validated first = await host.invoke(
          pkg.sourceId,
          kMethodFeed,
          <String, Object?>{'page': 1},
        );
        expect(first.feed, isNotNull);
        expect(first.feed!.items, isNotEmpty);
        expect(first.feed!.next, isNotNull, reason: 'mock 数据应有两页');

        final Validated second = await host.invoke(
          pkg.sourceId,
          kMethodFeed,
          <String, Object?>{'page': 2},
        );
        expect(second.feed, isNotNull);
        expect(second.feed!.next, isNull);
      } finally {
        await host.shutdown();
        await bridge.dispose();
        server?.kill(ProcessSignal.sigterm);
        await server?.exitCode.timeout(const Duration(seconds: 5), onTimeout: () => -1);
      }
    },
    skip: enabled ? false : '设置 PARK_ENGINE=1 才跑（依赖 harness/engine.js 与 mock-server）',
    timeout: const Timeout(Duration(seconds: 120)),
  );
}

Future<Process> _startMockServer(String repoRoot) async {
  final Process process = await Process.start(
    Platform.resolvedExecutable,
    <String>['run', 'bin/server.dart', '--port', '0'],
    workingDirectory: '$repoRoot/fixtures/mock-server',
  );
  return process;
}

Future<String> _readBaseUrl(Process process) async {
  final Completer<String> ready = Completer<String>();
  final StreamSubscription<String> sub = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((String line) {
    final RegExpMatch? hit = RegExp(r'listening on (http://\S+)').firstMatch(line);
    if (hit != null && !ready.isCompleted) ready.complete(hit.group(1));
  });
  process.stderr.transform(utf8.decoder).listen(stderr.write);
  unawaited(process.exitCode.then((int code) {
    if (!ready.isCompleted) ready.completeError(StateError('mock-server exited: $code'));
  }));
  final String url = await ready.future.timeout(const Duration(seconds: 40));
  await sub.cancel();
  return url;
}
