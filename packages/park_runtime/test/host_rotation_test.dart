/// `SPEC.md` 7.2「域名切换 + 当前域偏好」的用例。
///
/// 覆盖：连续 3 次传输类失败切域、成功清零、持久化复用、偏好失效回退、
/// 重写后仍走白名单、端口/路径/query 保留、一次 `fetch` 最多换域一次、
/// 非传输类错误不计数、全表轮完不绕回。
library;

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/fakes.dart';

const String _sourceId = 'com.demo.comic';

({SourceBridge bridge, FakeClock clock, ScriptedHttpTransport transport})
buildBridge({
  required List<ResponseScript> script,
  List<String> hosts = const <String>['api.one.test'],
  HostRotator? rotator,
  HostPreferencePersistence? preferencePersistence,
}) {
  final FakeClock clock = FakeClock();
  final ScriptedHttpTransport transport = ScriptedHttpTransport(script);
  final SourceBridge bridge = SourceBridge(
    clock: clock,
    transport: transport,
    hostRotator: rotator,
    hostPreferencePersistence: preferencePersistence,
  );
  bridge.attach(packageFor(hosts: hosts));
  return (bridge: bridge, clock: clock, transport: transport);
}

Future<Map<String, Object?>> fetchBridge(SourceBridge bridge, String url) async {
  final Object? raw = await bridge.call(
    _sourceId,
    'fetch',
    <String, Object?>{'url': url},
  );
  return raw! as Map<String, Object?>;
}

/// 期待失败并返回错误对象。
Future<ParkError> fetchError(SourceBridge bridge, String url) async {
  try {
    await bridge.call(_sourceId, 'fetch', <String, Object?>{'url': url});
  } on ParkError catch (error) {
    return error;
  }
  throw StateError('expected a ParkError from "$url"');
}

/// 传输层抛异常 → 桥映射成 `E_NETWORK`。
ResponseScript transportFailure() => throwing(StateError('connection reset'));

ResponseScript okResponse() => always(jsonResponse(<String, Object?>{'ok': true}));

List<String> hostsOf(ScriptedHttpTransport transport) =>
    transport.requests.map((HttpRequestSpec spec) => spec.url.host).toList();

void main() {
  group('HostRotator · 计数口径', () {
    test('首次用 hosts.first；偏好命中则用偏好（大小写不敏感）', () async {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['Api.One.Test', 'api.two.test'];
      expect(rotator.hostFor(_sourceId, hosts), 'Api.One.Test');
      await rotator.preference.setCurrent(_sourceId, 'API.TWO.TEST');
      expect(rotator.hostFor(_sourceId, hosts), 'api.two.test');
      expect(rotator.hostFor(_sourceId, const <String>[]), '');
    });

    test('连续 3 次 E_NETWORK / E_TIMEOUT 切下一个域，计数清零', () {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['a.test', 'b.test', 'c.test'];
      for (int i = 0; i < kHostFailureThreshold - 1; i++) {
        rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      }
      expect(rotator.hostFor(_sourceId, hosts), 'a.test');
      expect(rotator.failuresFor(_sourceId, 'a.test'), 2);
      rotator.recordFailure(_sourceId, 'a.test', ErrorCode.timeout, hosts);
      expect(rotator.preference.current(_sourceId), 'b.test');
      expect(rotator.hostFor(_sourceId, hosts), 'b.test');
      expect(rotator.failuresFor(_sourceId, 'a.test'), 0);
    });

    test('E_BLOCKED / E_HOST / E_AUTH / E_PARSE / E_LIMIT 不计数', () {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['a.test', 'b.test'];
      for (final ErrorCode code in <ErrorCode>[
        ErrorCode.blocked,
        ErrorCode.host,
        ErrorCode.auth,
        ErrorCode.parse,
        ErrorCode.limit,
      ]) {
        for (int i = 0; i < 5; i++) {
          rotator.recordFailure(_sourceId, 'a.test', code, hosts);
        }
      }
      expect(rotator.failuresFor(_sourceId, 'a.test'), 0);
      expect(rotator.hostFor(_sourceId, hosts), 'a.test');
      expect(rotator.preference.current(_sourceId), isNull);
    });

    test('一次成功清零该源计数', () {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['a.test', 'b.test'];
      rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      rotator.recordSuccess(_sourceId);
      rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      expect(rotator.failuresFor(_sourceId, 'a.test'), 1);
      expect(rotator.hostFor(_sourceId, hosts), 'a.test');
    });

    test('全表轮完仍失败：停在该域，不绕回第一域', () {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['a.test', 'b.test'];
      for (int i = 0; i < kHostFailureThreshold; i++) {
        rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      }
      expect(rotator.hostFor(_sourceId, hosts), 'b.test');
      for (int round = 0; round < 3; round++) {
        for (int i = 0; i < kHostFailureThreshold; i++) {
          rotator.recordFailure(_sourceId, 'b.test', ErrorCode.network, hosts);
        }
        expect(rotator.hostFor(_sourceId, hosts), 'b.test', reason: '第${round + 1}轮');
      }
      expect(rotator.isExhausted(_sourceId), isTrue);
    });

    test('失败后成功（任意域）解除 exhausted', () {
      final HostRotator rotator = HostRotator();
      const List<String> hosts = <String>['a.test', 'b.test'];
      for (int i = 0; i < kHostFailureThreshold; i++) {
        rotator.recordFailure(_sourceId, 'a.test', ErrorCode.network, hosts);
      }
      expect(rotator.hostFor(_sourceId, hosts), 'b.test');
      for (int i = 0; i < kHostFailureThreshold; i++) {
        rotator.recordFailure(_sourceId, 'b.test', ErrorCode.network, hosts);
      }
      expect(rotator.isExhausted(_sourceId), isTrue);
      rotator.recordSuccess(_sourceId, 'b.test');
      expect(rotator.isExhausted(_sourceId), isFalse);
      expect(rotator.failuresFor(_sourceId, 'b.test'), 0);
    });
  });

  group('MemoryHostPreference · 持久化', () {
    test('setCurrent 落盘；新实例 hydrate 后读到同一个域', () async {
      final MemoryHostPreferencePersistence persistence =
          MemoryHostPreferencePersistence();
      final MemoryHostPreference first =
          MemoryHostPreference(persistence: persistence);
      await first.setCurrent(_sourceId, 'b.test');
      expect(persistence.peek(_sourceId), 'b.test');
      expect(persistence.saveCount, 1);

      final MemoryHostPreference second =
          MemoryHostPreference(persistence: persistence);
      expect(second.current(_sourceId), isNull);
      await second.hydrate(_sourceId);
      expect(second.current(_sourceId), 'b.test');
      await second.hydrate(_sourceId); // 幂等：不重复 load
      expect(persistence.loadCount, 1);
    });

    test('clear 之后新实例也读不回旧域（落盘写空串）', () async {
      final MemoryHostPreferencePersistence persistence =
          MemoryHostPreferencePersistence();
      final MemoryHostPreference first =
          MemoryHostPreference(persistence: persistence);
      await first.setCurrent(_sourceId, 'b.test');
      first.clear(_sourceId);
      expect(first.current(_sourceId), isNull);
      await first.hydrate(_sourceId);
      expect(first.current(_sourceId), isNull);
      // 让 clear 里那次「落空串」跑完。
      await Future<void>.delayed(Duration.zero);
      expect(persistence.peek(_sourceId), '');

      final MemoryHostPreference second =
          MemoryHostPreference(persistence: persistence);
      await second.hydrate(_sourceId);
      expect(second.current(_sourceId), isNull);
    });

    test('不传 persistence 时纯内存，clear 后可重新载入', () async {
      final MemoryHostPreference preference = MemoryHostPreference();
      await preference.setCurrent(_sourceId, 'b.test');
      expect(preference.current(_sourceId), 'b.test');
      preference.clear(_sourceId);
      expect(preference.current(_sourceId), isNull);
      expect(preference.snapshot, isEmpty);
    });
  });

  group('SourceBridge · 域名切换', () {
    const List<String> threeHosts = <String>[
      'api.one.test',
      'api.two.test',
      'api.three.test',
    ];

    test('3 次连续 E_NETWORK → 切到第二域，第 4 次请求打在第二域', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[transportFailure()],
      );
      const String url = 'https://api.one.test/v1/feed?page=1';

      for (int i = 0; i < 3; i++) {
        final ParkError error = await fetchError(b.bridge, url);
        expect(error.code, ErrorCode.network, reason: '第${i + 1}次');
      }
      // 第 3 次失败触发切换：同一次 fetch 内已重写一次并重试（第 4 条请求）。
      expect(hostsOf(b.transport), <String>[
        'api.one.test',
        'api.one.test',
        'api.one.test',
        'api.two.test',
      ]);

      await fetchError(b.bridge, url);
      expect(b.transport.requests.last.url.host, 'api.two.test');
      expect(b.bridge.hostRotator.failuresFor(_sourceId, 'api.two.test'), 2);
    });

    test('E_TIMEOUT 同样计数（第 3 次超时后切域）', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[neverRespond],
      );
      const String url = 'https://api.one.test/v1/feed';
      for (int i = 0; i < 3; i++) {
        final ParkError error = await fetchError(b.bridge, url);
        expect(error.code, ErrorCode.timeout);
      }
      expect(b.transport.requests.last.url.host, 'api.two.test');
    });

    test('成功一次后计数清零：3 次失败中间夹一次成功不切', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[
          transportFailure(),
          transportFailure(),
          okResponse(),
          transportFailure(),
          transportFailure(),
          transportFailure(),
          okResponse(),
        ],
      );
      const String url = 'https://api.one.test/v1/feed';

      await fetchError(b.bridge, url); // 失败 1
      await fetchError(b.bridge, url); // 失败 2
      await fetchBridge(b.bridge, url); // 成功 → 清零
      await fetchError(b.bridge, url); // 失败 1
      await fetchError(b.bridge, url); // 失败 2
      expect(
        b.transport.requests.map((HttpRequestSpec spec) => spec.url.host),
        everyElement('api.one.test'),
        reason: '夹了成功的那一轮不该切域',
      );
      expect(b.bridge.hostRotator.failuresFor(_sourceId, 'api.one.test'), 2);

      // 失败 3 → 切到第二域并在同一次 fetch 内重试（脚本最后一条是成功）。
      await fetchBridge(b.bridge, url);
      expect(
        b.transport.requests
            .map((HttpRequestSpec spec) => spec.url.host)
            .toList()
            .sublist(5),
        <String>['api.one.test', 'api.two.test'],
      );
    });

    test('偏好持久化：新 SourceBridge 复用同一 persistence 时仍用第二域', () async {
      final MemoryHostPreferencePersistence persistence =
          MemoryHostPreferencePersistence();
      final first = buildBridge(
        hosts: threeHosts,
        preferencePersistence: persistence,
        script: <ResponseScript>[transportFailure()],
      );
      const String url = 'https://api.one.test/v1/feed';
      for (int i = 0; i < 3; i++) {
        await fetchError(first.bridge, url);
      }
      expect(persistence.peek(_sourceId), 'api.two.test');

      final second = buildBridge(
        hosts: threeHosts,
        preferencePersistence: persistence,
        script: <ResponseScript>[okResponse()],
      );
      await fetchBridge(second.bridge, url);
      expect(second.transport.requests.single.url.host, 'api.two.test');
      expect(persistence.loadCount, greaterThanOrEqualTo(1));
    });

    test('偏好指向已从 manifest 移除的域 → 回退第一域', () async {
      final MemoryHostPreferencePersistence persistence =
          MemoryHostPreferencePersistence();
      await persistence.save(_sourceId, 'api.gone.test');
      final b = buildBridge(
        hosts: threeHosts,
        preferencePersistence: persistence,
        script: <ResponseScript>[okResponse()],
      );
      await fetchBridge(b.bridge, 'https://api.one.test/v1/feed');
      expect(b.transport.requests.single.url.host, 'api.one.test');
    });

    test('重写后仍做白名单校验：偏好不在 hosts → 回退，绝不外发', () async {
      final MemoryHostPreference preference = MemoryHostPreference();
      await preference.setCurrent(_sourceId, 'evil.example');
      final b = buildBridge(
        hosts: threeHosts,
        rotator: HostRotator(preference: preference),
        script: <ResponseScript>[okResponse()],
      );
      await fetchBridge(b.bridge, 'https://api.one.test/v1/feed');
      expect(b.transport.requests.single.url.host, 'api.one.test');
      expect(
        b.transport.requests.any((HttpRequestSpec s) => s.url.host == 'evil.example'),
        isFalse,
      );

      // 插件自己写白名单外的域：依旧 E_HOST，且一条请求都不发。
      final int before = b.transport.requests.length;
      final ParkError error = await fetchError(b.bridge, 'https://evil.example/feed');
      expect(error.code, ErrorCode.host);
      expect(b.transport.requests.length, before);
    });

    test('重写只换 host：端口 / 路径 / query 原样保留', () async {
      final MemoryHostPreference preference = MemoryHostPreference();
      await preference.setCurrent(_sourceId, 'api.two.test');
      final b = buildBridge(
        hosts: threeHosts,
        rotator: HostRotator(preference: preference),
        script: <ResponseScript>[okResponse()],
      );
      await fetchBridge(
        b.bridge,
        'https://api.one.test:8443/v1/feed?page=2&q=a%20b',
      );
      final Uri sent = b.transport.requests.single.url;
      expect(sent.host, 'api.two.test');
      expect(sent.scheme, 'https');
      expect(sent.port, 8443);
      expect(sent.path, '/v1/feed');
      expect(sent.query, 'page=2&q=a%20b');
    });

    test('5xx 重试仍失败也算一次：3 次后下一次 fetch 打在第二域', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{}, status: 500)),
        ],
      );
      const String url = 'https://api.one.test/v1/feed';
      for (int i = 0; i < 3; i++) {
        final ParkError error = await fetchError(b.bridge, url);
        expect(error.code, ErrorCode.network, reason: '第${i + 1}次');
      }
      expect(b.bridge.hostRotator.preferredHostFor(_sourceId, threeHosts),
          'api.two.test');
      // 本次 fetch 不回写（throw 发生在重试之后），下一次请求才换域。
      expect(b.transport.requests.map((HttpRequestSpec spec) => spec.url.host),
          everyElement('api.one.test'));

      await fetchError(b.bridge, url);
      expect(b.transport.requests.last.url.host, 'api.two.test');
    });

    test('一次 fetch 内最多换域一次：第二次仍失败就按原逻辑报错', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[transportFailure()],
      );
      const String url = 'https://api.one.test/v1/feed';
      // 先把第一域顶到阈值前一次。
      await fetchError(b.bridge, url);
      await fetchError(b.bridge, url);
      expect(b.transport.requests.length, 2);

      final ParkError error = await fetchError(b.bridge, url);
      expect(error.code, ErrorCode.network);
      expect(hostsOf(b.transport).sublist(2), <String>[
        'api.one.test',
        'api.two.test',
      ]);
      expect(b.transport.requests.length, 4, reason: '只重试一次，不试第三域');
      expect(
        b.transport.requests.any(
          (HttpRequestSpec s) => s.url.host == 'api.three.test',
        ),
        isFalse,
      );
    });

    test('E_BLOCKED / E_AUTH 不计数，也不切域', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{}, status: 403)),
          always(jsonResponse(<String, Object?>{}, status: 403)),
          always(jsonResponse(<String, Object?>{}, status: 403)),
          always(jsonResponse(<String, Object?>{}, status: 401)),
        ],
      );
      const String url = 'https://api.one.test/v1/feed';
      for (int i = 0; i < 3; i++) {
        final ParkError blocked = await fetchError(b.bridge, url);
        expect(blocked.code, ErrorCode.blocked);
      }
      final ParkError auth = await fetchError(b.bridge, url);
      expect(auth.code, ErrorCode.auth);
      expect(b.bridge.hostRotator.failuresFor(_sourceId, 'api.one.test'), 0);
      expect(b.transport.requests, hasLength(4));
      expect(
        b.transport.requests.map((HttpRequestSpec spec) => spec.url.host),
        everyElement('api.one.test'),
      );
    });

    test('全表轮完仍失败：停在最后一个域，不回到第一域', () async {
      final b = buildBridge(
        hosts: const <String>['api.one.test', 'api.two.test'],
        script: <ResponseScript>[transportFailure()],
      );
      const String url = 'https://api.one.test/v1/feed';
      for (int i = 0; i < 12; i++) {
        await fetchError(b.bridge, url);
      }
      expect(b.transport.requests.last.url.host, 'api.two.test');
      expect(b.bridge.hostRotator.isExhausted(_sourceId), isTrue);
      expect(
        b.transport.requests.skip(3).map((HttpRequestSpec spec) => spec.url.host),
        everyElement('api.two.test'),
        reason: '切走之后不该再回到第一域',
      );
    });

    test('没有偏好时行为与 P1 完全一致（不改原 URL）', () async {
      final b = buildBridge(
        hosts: threeHosts,
        script: <ResponseScript>[okResponse()],
      );
      final Map<String, Object?> response =
          await fetchBridge(b.bridge, 'https://api.two.test/v1/feed?page=1');
      expect(response['status'], 200);
      expect(b.transport.requests.single.url.toString(),
          'https://api.two.test/v1/feed?page=1');
      expect(b.bridge.hostRotator.preference.current(_sourceId), isNull);
    });
  });
}
