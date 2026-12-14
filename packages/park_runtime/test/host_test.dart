import 'dart:async';

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/fakes.dart';

typedef HostFixture = ({
  RuntimeHost host,
  FakeEngineFactory factory,
  FakeClock clock,
  Breaker breaker,
  InstancePool pool,
  MemorySourceRegistry registry,
  SourceBridge bridge,
  SourcePackage pkg,
});

HostFixture buildHost({
  InvokeHandler? handler,
  bool feed = true,
  bool search = true,
  bool detail = true,
  bool chapter = true,
  Duration invokeTimeout = kInvokeTimeout,
  List<String> mediaKind = const <String>['comic'],
}) {
  final FakeClock clock = FakeClock();
  final FakeEngineFactory factory = FakeEngineFactory(
    handlerFor: handler == null
        ? null
        : (SourcePackage pkg) => handler,
  );
  final SourcePackage pkg = packageFor(
    feed: feed,
    search: search,
    detail: detail,
    chapter: chapter,
    mediaKind: mediaKind,
  );
  final MemorySourceRegistry registry = MemorySourceRegistry()..put(pkg);
  final SourceBridge bridge = SourceBridge(
    clock: clock,
    transport: ScriptedHttpTransport(<ResponseScript>[]),
  );
  final InstancePool pool = InstancePool(
    factory: factory,
    clock: clock,
    probe: MutableMemoryProbe(0),
    sweepInterval: null,
  );
  final Breaker breaker = Breaker(clock: clock);
  final RuntimeHost host = RuntimeHost(
    factory: factory,
    registry: registry,
    bridge: bridge,
    pool: pool,
    breaker: breaker,
    invokeTimeout: invokeTimeout,
    clock: clock,
  );
  return (
    host: host,
    factory: factory,
    clock: clock,
    breaker: breaker,
    pool: pool,
    registry: registry,
    bridge: bridge,
    pkg: pkg,
  );
}

Future<ParkError> captureError(Future<Object?> future) async {
  try {
    await future;
  } on ParkError catch (error) {
    return error;
  }
  fail('expected ParkError');
}

void main() {
  group('RuntimeHost 前置检查', () {
    test('registry 无此源 → E_NOTFOUND', () async {
      final h = buildHost();
      final ParkError error = await captureError(
        h.host.invoke('not.installed', 'feed', <String, Object?>{}),
      );
      expect(error.code, ErrorCode.notfound);
      expect(error.sourceKey, 'not.installed');
      expect(error.method, 'feed');
    });

    test('capabilities 未声明 → E_UNSUPPORTED，且不启动实例', () async {
      final h = buildHost(feed: false);
      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.unsupported);
      expect(h.factory.createCount, 0);
    });

    test('入参 > 64 KB → E_LIMIT，不计入熔断', () async {
      final h = buildHost();
      final ParkError error = await captureError(
        h.host.invoke('com.demo.comic', 'feed', <String, Object?>{
          'page': 1,
          'filter': <String, Object?>{'q': 'x' * (kMaxParamsBytes + 1)},
        }),
      );
      expect(error.code, ErrorCode.limit);
      expect(h.breaker.state('com.demo.comic').failures, 0);
      expect(h.factory.createCount, 0);
    });
  });

  group('RuntimeHost 执行与限额', () {
    test('30 s 超时 → E_TIMEOUT，回收实例并计入熔断', () async {
      final Completer<String> never = Completer<String>();
      final h = buildHost(handler: (String method, Map<String, Object?> params) => never.future);

      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.timeout);
      expect(h.clock.sleeps, contains(kInvokeTimeout));

      await Future<void>.delayed(Duration.zero);
      expect(h.factory.disposedCount, 1, reason: '超时即回收实例');
      expect(h.pool.liveCount, 0);
      expect(h.breaker.state('com.demo.comic').failures, 1);
    });

    test('返回体 > 2 MB → E_LIMIT', () async {
      final String huge = 'x' * (kMaxResultBytes + 1024);
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async =>
            okEnvelope(<String, Object?>{'items': <Object?>[], 'next': huge}),
      );
      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.limit);
    });

    test('形状坏 → E_PARSE，message 带字段路径', () async {
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async =>
            okEnvelope(<String, Object?>{
          'items': <Object?>[
            <String, Object?>{'id': 1, 'title': 'x', 'tags': <Object?>[], 'mediaKind': 'comic'},
          ],
        }),
      );
      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.parse);
      expect(error.message, contains('feed.items[0].id'));
    });

    test('引擎 {ok:false,error} → 用 ParkError.fromJson 转换（E_AUTH 不计熔断）', () async {
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async =>
            errEnvelope('E_AUTH', '登录过期了'),
      );
      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.auth);
      expect(error.message, '登录过期了');
      expect(error.retryable, isFalse);
      expect(h.breaker.state('com.demo.comic').failures, 0);
    });

    test('引擎返回非法 JSON → E_INTERNAL', () async {
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async => '{"items":',
      );
      final ParkError error =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(error.code, ErrorCode.internal);
    });
  });

  group('RuntimeHost 成功路径', () {
    test('feed 返回 FeedPage（两页游标可用）', () async {
      final h = buildHost();
      final Validated first =
          await h.host.invoke('com.demo.comic', 'feed', <String, Object?>{'page': 1});
      expect(first.feed, isNotNull);
      expect(first.feed!.items.length, 2);
      expect(first.feed!.next, '2');
      expect(first.feed!.items.first.id, 'comic-0');

      final Validated second = await h.host.invoke(
        'com.demo.comic',
        'feed',
        <String, Object?>{'page': 2, 'cursor': first.feed!.next},
      );
      expect(second.feed!.next, '2');
      expect(h.factory.engineFor('com.demo.comic').callParams.last['cursor'], '2');
    });

    test('detail 返回 DetailResult，章节正序', () async {
      final h = buildHost();
      final Validated result =
          await h.host.invoke('com.demo.comic', 'detail', <String, Object?>{'id': 'comic-1'});
      expect(result.detail, isNotNull);
      expect(result.detail!.chapters.length, 2);
      expect(result.detail!.chapters.map((Chapter c) => c.index), <int>[1, 2]);
    });

    test('chapter 返回 ComicPayload', () async {
      final h = buildHost();
      final Validated result = await h.host.invoke(
        'com.demo.comic',
        'chapter',
        <String, Object?>{'id': 'comic-1-c1'},
      );
      expect(result.chapter, isA<ComicPayload>());
      final ComicPayload payload = result.chapter! as ComicPayload;
      expect(payload.pages.single.url, contains('1.png'));
    });

    test('search 与 novel 载荷', () async {
      final FakeClock clock = FakeClock();
      final FakeEngineFactory factory = FakeEngineFactory(
        handlerFor: (SourcePackage pkg) =>
            (String method, Map<String, Object?> params) async {
          if (method == 'search') {
            return okEnvelope(feedData(next: null, mediaKind: 'novel'));
          }
          if (method == 'chapter') return okEnvelope(novelChapterData());
          return defaultInvoke(method, params);
        },
      );
      final SourcePackage pkg =
          packageFor(mediaKind: const <String>['novel']);
      final MemorySourceRegistry registry = MemorySourceRegistry()..put(pkg);
      final RuntimeHost host = RuntimeHost(
        factory: factory,
        registry: registry,
        bridge: SourceBridge(
          clock: clock,
          transport: ScriptedHttpTransport(<ResponseScript>[]),
        ),
        pool: InstancePool(
          factory: factory,
          clock: clock,
          probe: MutableMemoryProbe(0),
          sweepInterval: null,
        ),
        breaker: Breaker(clock: clock),
        clock: clock,
      );

      final Validated search = await host.invoke(
        'com.demo.comic',
        'search',
        <String, Object?>{'query': 'x', 'page': 1},
      );
      expect(search.feed!.next, isNull);

      final Validated chapter = await host.invoke(
        'com.demo.comic',
        'chapter',
        <String, Object?>{'id': 'c1'},
      );
      expect(chapter.chapter, isA<NovelPayload>());
      expect((chapter.chapter! as NovelPayload).content, '正文内容');
    });
  });

  group('RuntimeHost × Breaker', () {
    test('连续 5 次失败后打开，第 6 次直接 E_BLOCKED 且不再调引擎', () async {
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async =>
            errEnvelope('E_INTERNAL', '插件崩了'),
      );
      for (int i = 0; i < kBreakerFailureThreshold; i++) {
        final ParkError error =
            await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
        expect(error.code, ErrorCode.internal);
      }
      expect(h.breaker.isOpen('com.demo.comic'), isTrue);
      final int callsBefore = h.factory.engineFor('com.demo.comic').calls.length;
      expect(callsBefore, 5);

      final ParkError blocked =
          await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      expect(blocked.code, ErrorCode.blocked);
      expect(h.factory.engineFor('com.demo.comic').calls.length, callsBefore,
          reason: '打开期间不调用引擎');

      h.clock.advance(const Duration(minutes: 10, seconds: 1));
      expect(h.breaker.isOpen('com.demo.comic'), isFalse, reason: '冷却后可放行');
    });

    test('成功一次清空失败计数', () async {
      final h = buildHost(
        handler: (String method, Map<String, Object?> params) async =>
            errEnvelope('E_INTERNAL', '坏一次'),
      );
      for (int i = 0; i < 4; i++) {
        await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
      }
      expect(h.breaker.state('com.demo.comic').failures, 4);

      h.factory.engineFor('com.demo.comic').handler = defaultInvoke;
      await h.host.invoke('com.demo.comic', 'feed', <String, Object?>{});
      expect(h.breaker.state('com.demo.comic').failures, 0);
    });
  });

  test('ParkRuntime.standard 把池的回收钩子接到 bridge.flush', () async {
    final FakeClock clock = FakeClock();
    final FakeEngineFactory factory = FakeEngineFactory();
    final SourcePackage pkg = packageFor();
    final MemoryStorePersistence storePersistence = MemoryStorePersistence();
    final ParkRuntime runtime = ParkRuntime.standard(
      factory: factory,
      registry: MemorySourceRegistry()..put(pkg),
      clock: clock,
      storePersistence: storePersistence,
      transport: ScriptedHttpTransport(<ResponseScript>[]),
      sweepInterval: null,
    );

    await runtime.host.invoke('com.demo.comic', 'feed', <String, Object?>{});
    await runtime.bridge.call('com.demo.comic', 'store.set', <String, Object?>{
      'key': 'k',
      'value': 'v',
    });
    await runtime.shutdown();

    expect(runtime.pool.liveCount, 0);
    expect(factory.disposedCount, 1);
    expect(
      storePersistence.savedSources,
      contains('com.demo.comic'),
      reason: '销毁实例前先落盘 store',
    );
  });

  test('shutdown 关闭池并销毁实例', () async {
    final h = buildHost();
    await h.host.invoke('com.demo.comic', 'feed', <String, Object?>{});
    expect(h.pool.liveCount, 1);
    await h.host.shutdown();
    expect(h.pool.liveCount, 0);
    expect(h.factory.disposedCount, 1);

    final ParkError error =
        await captureError(h.host.invoke('com.demo.comic', 'feed', <String, Object?>{}));
    expect(error.code, ErrorCode.internal, reason: '池已关闭');
  });
}
