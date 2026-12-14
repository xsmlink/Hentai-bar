import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/fakes.dart';

/// 建池：默认不自动清扫，测试手动 `sweepIdle()`（时间判断全走假时钟）。
({
  InstancePool pool,
  FakeEngineFactory factory,
  FakeClock clock,
  List<String> evictions,
  List<String> logs,
}) build({
  MutableMemoryProbe? probe,
  int maxInstances = kMaxPoolInstances,
  List<PoolEvictionHook>? extraHooks,
}) {
  final FakeClock clock = FakeClock();
  final FakeEngineFactory factory = FakeEngineFactory();
  final List<String> evictions = <String>[];
  final List<String> logs = <String>[];
  final InstancePool pool = InstancePool(
    factory: factory,
    clock: clock,
    probe: probe ?? MutableMemoryProbe(0),
    maxInstances: maxInstances,
    sweepInterval: null,
    hooks: <PoolEvictionHook>[
      (SourcePackage pkg, EvictionReason reason) async {
        evictions.add('${pkg.sourceId}:${reason.wire}');
      },
      ...?extraHooks,
    ],
    log: logs.add,
  );
  return (
    pool: pool,
    factory: factory,
    clock: clock,
    evictions: evictions,
    logs: logs,
  );
}

void main() {
  const int mb = 1024 * 1024;

  group('InstancePool 容量与 LRU', () {
    test('同时存活 ≤6；第 7 个源回收最久未用的空闲实例', () async {
      final r = build();
      for (int i = 0; i < 6; i++) {
        final PooledInstance lease = await r.pool.acquire(packageFor(id: 'src-$i'));
        lease.release();
        r.clock.advance(const Duration(seconds: 1));
      }
      expect(r.pool.liveCount, 6);
      expect(r.factory.createCount, 6);

      final PooledInstance seventh =
          await r.pool.acquire(packageFor(id: testId('src-6')));
      expect(r.pool.liveCount, 6, reason: '池上限仍是 6');
      expect(r.pool.isLive(testId('src-0')), isFalse, reason: '最久未用的 src-0 被回收');
      expect(r.pool.isLive(testId('src-6')), isTrue);
      expect(r.evictions, contains('${testId('src-0')}:lru'));
      expect(r.factory.disposedCount, 1);
      seventh.release();
    });

    test('同源并发调用只创建一个实例（懒启动，不并发创建）', () async {
      final FakeEngineFactory factory =
          FakeEngineFactory(createDelay: const Duration(milliseconds: 10));
      final InstancePool pool =
          InstancePool(factory: factory, clock: FakeClock());

      final SourcePackage pkg = packageFor();
      final List<PooledInstance> leases = await Future.wait<PooledInstance>(
        <Future<PooledInstance>>[
          pool.acquire(pkg),
          pool.acquire(pkg),
          pool.acquire(pkg),
        ],
      );
      expect(factory.createCount, 1);
      expect(factory.createsBySource['com.demo.comic'], 1);
      expect(factory.peakConcurrentCreates, 1);
      expect(identical(leases[0].instance, leases[1].instance), isTrue);
      expect(identical(leases[1].instance, leases[2].instance), isTrue);
      for (final PooledInstance lease in leases) {
        lease.release();
      }
    });

    test('池满且全部忙时排队，释放后放行（不淘汰忙实例）', () async {
      // 用真实时钟：假时钟的 sleep 会在微秒内把 60 s 的排队上限烧完。
      final FakeEngineFactory factory = FakeEngineFactory();
      final List<String> evictions = <String>[];
      final InstancePool pool = InstancePool(
        factory: factory,
        clock: const SystemClock(),
        maxInstances: 1,
        sweepInterval: null,
        hooks: <PoolEvictionHook>[
          (SourcePackage pkg, EvictionReason reason) async {
            evictions.add('${pkg.sourceId}:${reason.wire}');
          },
        ],
      );
      final PooledInstance busy = await pool.acquire(packageFor(id: testId('src-a')));

      final Future<PooledInstance> waiting =
          pool.acquire(packageFor(id: testId('src-b')));
      bool done = false;
      waiting.then<void>((PooledInstance _) {
        done = true;
      }, onError: (Object _) {
        done = true;
      });

      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(done, isFalse, reason: '容量不足时排队，不并发创建');
      expect(factory.createCount, 1);
      expect(evictions, isEmpty, reason: '排队期间不淘汰忙实例');

      busy.release();
      final PooledInstance second = await waiting;
      expect(second.sourceId, testId('src-b'));
      // 释放后空闲实例按 LRU 被回收（`SPEC.md` 5.2），池仍是 1 个存活实例。
      expect(pool.liveCount, 1);
      second.release();
      expect(pool.liveCount, 1);
      await pool.close();
    });
  });

  group('InstancePool 空闲回收', () {
    test('空闲 5 分钟回收，销毁前先跑落盘钩子', () async {
      final r = build();
      final PooledInstance lease = await r.pool.acquire(packageFor());
      lease.release();

      r.clock.advance(const Duration(minutes: 4, seconds: 59));
      expect(await r.pool.sweepIdle(), 0);

      r.clock.advance(const Duration(seconds: 2));
      expect(await r.pool.sweepIdle(), 1);
      expect(r.evictions, <String>['com.demo.comic:idle']);
      expect(r.factory.disposedCount, 1);
      expect(r.pool.liveCount, 0);
    });

    test('忙的实例不回收，只回收空闲的', () async {
      final r = build();
      final PooledInstance busy = await r.pool.acquire(packageFor(id: testId('src-a')));
      final PooledInstance idle = await r.pool.acquire(packageFor(id: testId('src-b')));
      idle.release();

      r.clock.advance(const Duration(minutes: 6));
      expect(await r.pool.sweepIdle(), 1);
      expect(r.pool.isLive(testId('src-a')), isTrue);
      expect(r.pool.isLive(testId('src-b')), isFalse);
      busy.release();
    });

    test('关闭池会销毁全部实例并落盘（reason=shutdown）', () async {
      final r = build();
      (await r.pool.acquire(packageFor(id: testId('src-a')))).release();
      (await r.pool.acquire(packageFor(id: testId('src-b')))).release();

      await r.pool.close();
      expect(r.pool.liveCount, 0);
      expect(r.factory.disposedCount, 2);
      expect(
        r.evictions,
        containsAll(<String>[
          '${testId('src-a')}:shutdown',
          '${testId('src-b')}:shutdown',
        ]),
      );
    });

    test('discard 会销毁实例（超时路径）', () async {
      final r = build();
      final PooledInstance lease = await r.pool.acquire(packageFor());
      lease.discard(reason: EvictionReason.timeout);
      await Future<void>.delayed(Duration.zero);
      expect(r.pool.liveCount, 0);
      expect(r.factory.disposedCount, 1);
      expect(r.evictions, contains('com.demo.comic:timeout'));
    });
  });

  group('InstancePool 内存软硬线', () {
    test('软线 250 MB：只提前回收空闲实例，不阻塞新调用', () async {
      final MutableMemoryProbe probe = MutableMemoryProbe(300 * mb);
      final r = build(probe: probe);

      final PooledInstance busy =
          await r.pool.acquire(packageFor(id: testId('src-busy')));
      final PooledInstance idle =
          await r.pool.acquire(packageFor(id: testId('src-idle')));
      idle.release();
      r.clock.advance(const Duration(seconds: 1));

      final PooledInstance fresh =
          await r.pool.acquire(packageFor(id: testId('src-new')));
      expect(r.pool.isLive(testId('src-busy')), isTrue, reason: '忙实例不回收');
      expect(r.pool.isLive(testId('src-idle')), isFalse, reason: '空闲实例被提前回收');
      expect(r.pool.isLive(testId('src-new')), isTrue, reason: '新调用不被阻塞');
      expect(r.evictions, contains('${testId('src-idle')}:softLimit'));
      fresh.release();
      busy.release();
    });

    test('硬线 350 MB：不再新开实例，排队后报 E_BLOCKED 并记日志', () async {
      final MutableMemoryProbe probe = MutableMemoryProbe(400 * mb);
      final r = build(probe: probe);

      await expectLater(
        r.pool.acquire(packageFor(id: testId('src-hard'))),
        throwsA(
          isA<ParkError>().having(
            (ParkError e) => e.code,
            'code',
            ErrorCode.blocked,
          ),
        ),
      );
      expect(r.factory.createCount, 0, reason: '硬线期间绝不新开实例');
      expect(
        r.logs.any((String line) => line.contains('hard line')),
        isTrue,
        reason: '排队与拒绝都要留日志',
      );
      expect(r.clock.sleeps, isNotEmpty, reason: '排队是 sleep 轮询，不是忙等');
    });

    test('硬线下先回收空闲实例；钩子降内存后新调用放行', () async {
      final MutableMemoryProbe probe = MutableMemoryProbe(0);
      final FakeClock clock = FakeClock();
      final FakeEngineFactory factory = FakeEngineFactory();
      final List<String> evictions = <String>[];
      final InstancePool pool = InstancePool(
        factory: factory,
        clock: clock,
        probe: probe,
        sweepInterval: null,
        hooks: <PoolEvictionHook>[
          (SourcePackage pkg, EvictionReason reason) async {
            evictions.add('${pkg.sourceId}:${reason.wire}');
            // 模拟「销毁实例真的把内存还给系统」。
            if (reason == EvictionReason.softLimit) probe.bytes = 100 * mb;
          },
        ],
      );

      final PooledInstance idle =
          await pool.acquire(packageFor(id: testId('src-idle')));
      idle.release();
      probe.bytes = 400 * mb;

      final PooledInstance lease =
          await pool.acquire(packageFor(id: testId('src-next')));
      expect(pool.isLive(testId('src-idle')), isFalse, reason: '内存压力下先回收空闲实例');
      expect(pool.isLive(testId('src-next')), isTrue);
      expect(evictions, contains('${testId('src-idle')}:softLimit'));
      lease.release();
      await pool.close();
    });
  });
}
