/// `NodeEngineFactory` / `NodeEngineClient` 的线协议测试（契约 §3）。
///
/// 用一个自带的桩引擎脚本跑真 `node`，不依赖 `harness/engine.js`（那是 fixtures-dev
/// 的产物）。没装 node 的环境自动跳过。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/fakes.dart';

/// 桩引擎：按契约 NDJSON 收发，`feed` 会发一次 `bridge.now` 并回显结果。
const String _stubEngine = r'''
'use strict';
const readline = require('readline');
const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
let waiting = null;
function out(obj) { process.stdout.write(JSON.stringify(obj) + '\n'); }
rl.on('line', (line) => {
  if (!line.trim()) return;
  let msg;
  try { msg = JSON.parse(line); } catch (e) { return; }
  switch (msg.t) {
    case 'load':
      out({ t: 'loaded', ok: true });
      break;
    case 'invoke':
      if (msg.method === 'feed') {
        waiting = msg.rid;
        out({ t: 'bridge', rid: 'b1', api: 'now', args: {} });
      } else if (msg.method === 'fail') {
        out({ t: 'result', rid: msg.rid, ok: false,
              error: { code: 'E_AUTH', message: 'need login' } });
      } else if (msg.method === 'crash') {
        process.exit(3);
      }
      // 'hang' 故意不应答，等宿主判超时
      break;
    case 'bridgeResult':
      if (waiting !== null) {
        out({ t: 'result', rid: waiting, ok: true, data: {
          items: [{ id: 'w1', title: String(msg.result), tags: [], mediaKind: 'comic' }],
          next: null,
        }});
        waiting = null;
      }
      break;
    case 'dispose':
      process.exit(0);
      break;
    default:
      break;
  }
});
''';

String? _nodeExecutable() {
  try {
    final ProcessResult result =
        Process.runSync('node', <String>['--version']);
    if (result.exitCode == 0) return 'node';
  } on Object {
    return null;
  }
  return null;
}

void main() {
  final String? node = _nodeExecutable();
  final String? skipReason = node == null ? 'node not found' : null;

  late Directory tempDir;
  late SourcePackage pkg;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('park_engine_stub');
    File('${tempDir.path}/engine.js').writeAsStringSync(_stubEngine);
    pkg = SourcePackage(
      sourceId: 'com.demo.comic',
      dir: tempDir.path,
      manifest: manifestFor(),
    );
  });

  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  /// 造一个连到桩引擎的实例。
  Future<({NodeEngineClient engine, SourceBridge bridge, FakeClock clock})>
      startEngine({Duration invokeTimeout = const Duration(seconds: 30)}) async {
    final FakeClock clock = FakeClock();
    // load 握手要等真进程 I/O，所以超时竞速用真实时钟，其余用假时钟也行；
    // 这里统一用真实时钟，语义最接近生产。
    const SystemClock realClock = SystemClock();
    final SourceBridge bridge = SourceBridge(
      clock: clock,
      transport: ScriptedHttpTransport(<ResponseScript>[]),
    );
    bridge.attach(pkg); // 引擎发来的 bridge 请求要能找到该源
    final NodeEngineFactory factory = NodeEngineFactory(
      enginePath: '${tempDir.path}/engine.js',
      bridge: bridge,
      clock: realClock,
      workingDirectory: tempDir.path,
      invokeTimeout: invokeTimeout,
    );
    final EngineInstance instance = await factory.create(pkg);
    return (
      engine: instance as NodeEngineClient,
      bridge: bridge,
      clock: clock,
    );
  }

  test('load + invoke + bridge 往返（NDJSON 三向都通）', () async {
    final r = await startEngine();
    expect(r.engine.isDead, isFalse);

    final String raw = await r.engine.invoke('feed', <String, Object?>{'page': 1});
    final Map<String, Object?> envelope =
        jsonDecode(raw) as Map<String, Object?>;
    expect(envelope['ok'], isTrue);
    final Map<String, Object?> data =
        envelope['data']! as Map<String, Object?>;
    final List<Object?> items = data['items']! as List<Object?>;
    expect(items.length, 1);
    final Map<String, Object?> work = items.first! as Map<String, Object?>;
    // 桩引擎把 bridge.now 的结果回显成 title —— 证明 bridge 往返真的通了。
    expect(int.tryParse(work['title']! as String), isNotNull);
    expect(work['mediaKind'], 'comic');

    await r.engine.dispose();
  }, skip: skipReason, timeout: const Timeout(Duration(seconds: 60)));

  test('引擎 {ok:false,error} 原样带回（由 RuntimeHost 转换）', () async {
    final r = await startEngine();
    final String raw = await r.engine.invoke('fail', <String, Object?>{});
    final Map<String, Object?> envelope =
        jsonDecode(raw) as Map<String, Object?>;
    expect(envelope['ok'], isFalse);
    final Map<String, Object?> error =
        envelope['error']! as Map<String, Object?>;
    expect(error['code'], 'E_AUTH');
    expect(error['message'], 'need login');
    await r.engine.dispose();
  }, skip: skipReason, timeout: const Timeout(Duration(seconds: 60)));

  test('30 s 无 result → E_TIMEOUT 并杀进程', () async {
    final r = await startEngine(invokeTimeout: const Duration(milliseconds: 300));
    await expectLater(
      r.engine.invoke('hang', <String, Object?>{}),
      throwsA(
        isA<ParkError>().having(
          (ParkError e) => e.code,
          'code',
          ErrorCode.timeout,
        ),
      ),
    );
    expect(r.engine.isDead, isTrue);
  }, skip: skipReason, timeout: const Timeout(Duration(seconds: 60)));

  test('进程意外退出 → E_INTERNAL', () async {
    final r = await startEngine();
    await expectLater(
      r.engine.invoke('crash', <String, Object?>{}),
      throwsA(
        isA<ParkError>().having(
          (ParkError e) => e.code,
          'code',
          ErrorCode.internal,
        ),
      ),
    );
  }, skip: skipReason, timeout: const Timeout(Duration(seconds: 60)));

  test('dispose 后调用 → E_INTERNAL', () async {
    final r = await startEngine();
    await r.engine.dispose();
    expect(r.engine.isDead, isTrue);
    await expectLater(
      r.engine.invoke('feed', <String, Object?>{}),
      throwsA(isA<ParkError>()),
    );
  }, skip: skipReason, timeout: const Timeout(Duration(seconds: 60)));
}
