import 'dart:async';
import 'dart:io' show SocketException;

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/fakes.dart';

/// 建桥：默认白名单 `127.0.0.1`，传输层脚本化。
({
  SourceBridge bridge,
  FakeClock clock,
  ScriptedHttpTransport transport,
  MemoryStorePersistence storePersistence,
  MemoryCookiePersistence cookiePersistence,
  SourcePackage pkg,
}) buildBridge({
  List<ResponseScript> script = const <ResponseScript>[],
  List<String> hosts = const <String>['127.0.0.1'],
  Map<String, Object?>? rateLimit,
  AuthLauncher? authLauncher,
  int logCapacity = 200,
}) {
  final FakeClock clock = FakeClock();
  final ScriptedHttpTransport transport = ScriptedHttpTransport(script);
  final MemoryStorePersistence storePersistence = MemoryStorePersistence();
  final MemoryCookiePersistence cookiePersistence = MemoryCookiePersistence();
  final SourceBridge bridge = SourceBridge(
    clock: clock,
    transport: transport,
    storePersistence: storePersistence,
    cookiePersistence: cookiePersistence,
    authLauncher: authLauncher,
    logCapacity: logCapacity,
  );
  final SourcePackage pkg = packageFor(hosts: hosts, rateLimit: rateLimit);
  bridge.attach(pkg);
  return (
    bridge: bridge,
    clock: clock,
    transport: transport,
    storePersistence: storePersistence,
    cookiePersistence: cookiePersistence,
    pkg: pkg,
  );
}

void main() {
  group('SourceBridge · hosts 白名单', () {
    test('白名单内的域放行；端口不参与校验', () async {
      final b = buildBridge(
        script: <ResponseScript>[always(jsonResponse(<String, Object?>{'ok': true}))],
      );
      final Object? result = await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/v1/feed?page=1',
      });
      expect(result, isA<Map<String, Object?>>());
      final Map<String, Object?> response = result! as Map<String, Object?>;
      expect(response['status'], 200);
      expect(response['text'], contains('ok'));
      expect(b.transport.requests.single.url.port, 8787);
    });

    test('白名单外 → E_HOST（含子域与 IP 变体）', () async {
      final b = buildBridge();
      for (final String url in <String>[
        'http://evil.example/feed',
        'http://127.0.0.1.evil.example/feed',
        'http://localhost/feed',
        'http://10.0.0.2:8787/feed',
      ]) {
        await expectLater(
          b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{'url': url}),
          throwsA(
            isA<ParkError>().having(
              (ParkError e) => e.code,
              'code',
              ErrorCode.host,
            ),
          ),
          reason: url,
        );
      }
      expect(b.transport.requests, isEmpty);
    });

    test('非 http/https → E_HOST', () async {
      final b = buildBridge();
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'file:///etc/passwd',
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.host),
        ),
      );
    });

    test('白名单外的域名会写日志（供安装页/排障用）', () async {
      final b = buildBridge();
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://evil.example/x',
        }),
        throwsA(isA<ParkError>()),
      );
      expect(
        b.bridge.exportLogs('com.demo.comic'),
        contains('non-whitelisted host'),
      );
    });
  });

  group('SourceBridge · store', () {
    test('get/set/remove 与 1 MB 上限', () async {
      final b = buildBridge();
      expect(
        await b.bridge.call('com.demo.comic', 'store.get', <String, Object?>{
          'key': 'baseUrl',
        }),
        isNull,
      );
      expect(
        await b.bridge.call('com.demo.comic', 'store.set', <String, Object?>{
          'key': 'baseUrl',
          'value': 'http://127.0.0.1:8787',
        }),
        isTrue,
      );
      expect(
        await b.bridge.call('com.demo.comic', 'store.get', <String, Object?>{
          'key': 'baseUrl',
        }),
        'http://127.0.0.1:8787',
      );

      final String tooBig = 'x' * (kMaxStoreBytes + 1024);
      await expectLater(
        b.bridge.call('com.demo.comic', 'store.set', <String, Object?>{
          'key': 'blob',
          'value': tooBig,
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.limit),
        ),
      );
      // 超限写入不留半截。
      expect(
        await b.bridge.call('com.demo.comic', 'store.get', <String, Object?>{
          'key': 'blob',
        }),
        isNull,
      );
      expect(
        await b.bridge.call('com.demo.comic', 'store.remove', <String, Object?>{
          'key': 'baseUrl',
        }),
        isTrue,
      );
    });

    test('flush 后重建桥，store 与 Cookie 都还在（销毁实例不丢本地状态）', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'ok': true},
              setCookie: <String>['sid=abc123; Path=/'])),
        ],
      );
      await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/login',
      });
      await b.bridge.call('com.demo.comic', 'store.set', <String, Object?>{
        'key': 'token',
        'value': 'abc',
      });
      await b.bridge.flush('com.demo.comic');
      expect(b.storePersistence.savedSources, contains('com.demo.comic'));
      expect(b.cookiePersistence.savedSources, contains('com.demo.comic'));

      final SourceBridge second = SourceBridge(
        clock: b.clock,
        transport: b.transport,
        storePersistence: b.storePersistence,
        cookiePersistence: b.cookiePersistence,
      );
      second.attach(b.pkg);
      expect(
        await second.call('com.demo.comic', 'store.get', <String, Object?>{
          'key': 'token',
        }),
        'abc',
      );
      expect(
        second.cookieSnapshot('com.demo.comic'),
        containsPair('127.0.0.1\u0000sid', 'abc123'),
      );
    });
  });

  group('SourceBridge · fetch 超时与重试', () {
    test('单请求 15 s 超时 → E_TIMEOUT（假时钟直接判超时）', () async {
      final b = buildBridge(script: <ResponseScript>[neverRespond]);
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/slow',
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.timeout),
        ),
      );
      expect(b.clock.sleeps, contains(kRequestTimeout));
    });

    test('插件传更小的 timeoutMs 时按它算', () async {
      final b = buildBridge(script: <ResponseScript>[neverRespond]);
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/slow',
          'timeoutMs': 3000,
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.timeout),
        ),
      );
      expect(b.transport.requests.single.timeout, const Duration(seconds: 3));
    });

    test('429 按 Retry-After 重试后成功', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'err': 1},
              status: 429, headers: <String, String>{'retry-after': '2'})),
          always(jsonResponse(<String, Object?>{'items': <Object?>[]})),
        ],
      );
      final Map<String, Object?> response = (await b.bridge.call(
        'com.demo.comic',
        'fetch',
        <String, Object?>{'url': 'http://127.0.0.1:8787/feed'},
      ))! as Map<String, Object?>;
      expect(response['status'], 200);
      expect(b.transport.requests.length, 2);
      expect(b.clock.sleeps, contains(const Duration(seconds: 2)));
    });

    test('429 没有 Retry-After：1s → 3s → 9s 退避，最多 3 次后 E_BLOCKED', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'err': 1}, status: 429)),
        ],
      );
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/feed',
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.blocked),
        ),
      );
      expect(b.transport.requests.length, 4, reason: '首次 + 3 次重试');
      expect(
        b.clock.sleeps,
        containsAll(<Duration>[
          const Duration(seconds: 1),
          const Duration(seconds: 3),
          const Duration(seconds: 9),
        ]),
      );
    });

    test('503 走 Retry-After 分支', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'err': 1},
              status: 503, headers: <String, String>{'retry-after': '1'})),
          always(jsonResponse(<String, Object?>{'ok': true})),
        ],
      );
      final Object? result = await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/feed',
      });
      expect((result! as Map<String, Object?>)['status'], 200);
      expect(b.transport.requests.length, 2);
    });

    test('5xx 重试 1 次后成功', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'err': 1}, status: 500)),
          always(jsonResponse(<String, Object?>{'ok': true})),
        ],
      );
      final Object? result = await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/feed',
      });
      expect((result! as Map<String, Object?>)['status'], 200);
      expect(b.transport.requests.length, 2);
      expect(b.clock.sleeps, contains(kServerErrorRetryDelay));
    });

    test('5xx 两次都失败 → E_NETWORK', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'err': 1}, status: 502)),
        ],
      );
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/feed',
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.network),
        ),
      );
      expect(b.transport.requests.length, 2);
    });

    test('连接失败 → E_NETWORK', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          throwing(const SocketException('connection refused')),
        ],
      );
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/feed',
        }),
        throwsA(
          isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.network),
        ),
      );
    });

    test('401 → E_AUTH；403 → E_BLOCKED；404 原样返回给插件', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{}, status: 401)),
          always(jsonResponse(<String, Object?>{}, status: 403)),
          always(jsonResponse(<String, Object?>{}, status: 404)),
        ],
      );
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/a',
        }),
        throwsA(isA<ParkError>()
            .having((ParkError e) => e.code, 'code', ErrorCode.auth)),
      );
      await expectLater(
        b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
          'url': 'http://127.0.0.1:8787/b',
        }),
        throwsA(isA<ParkError>()
            .having((ParkError e) => e.code, 'code', ErrorCode.blocked)),
      );
      final Map<String, Object?> notFound = (await b.bridge.call(
        'com.demo.comic',
        'fetch',
        <String, Object?>{'url': 'http://127.0.0.1:8787/c'},
      ))! as Map<String, Object?>;
      expect(notFound['status'], 404);
    });

    test('自动带该源 Cookie 罐', () async {
      final b = buildBridge(
        script: <ResponseScript>[
          always(jsonResponse(<String, Object?>{'ok': true},
              setCookie: <String>['sid=abc123; Path=/; HttpOnly'])),
          always(jsonResponse(<String, Object?>{'ok': true})),
        ],
      );
      await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/login',
      });
      await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/feed',
      });
      expect(
        b.transport.requests[1].headers['cookie'],
        contains('sid=abc123'),
      );
      expect(b.bridge.cookieSnapshot('com.demo.comic'),
          containsPair('127.0.0.1\u0000sid', 'abc123'));
    });

    test('插件自带的 header 原样透传', () async {
      final b = buildBridge(
        script: <ResponseScript>[always(jsonResponse(<String, Object?>{'ok': true}))],
      );
      await b.bridge.call('com.demo.comic', 'fetch', <String, Object?>{
        'url': 'http://127.0.0.1:8787/feed',
        'method': 'post',
        'headers': <String, Object?>{'X-Token': 't', 'referer': 'http://127.0.0.1/'},
        'body': 'a=1',
      });
      final HttpRequestSpec spec = b.transport.requests.single;
      expect(spec.method, 'POST');
      expect(spec.headers['X-Token'], 't');
      expect(spec.body, 'a=1');
    });
  });

  group('SourceBridge · 其它白名单 API', () {
    test('crypto.digest / crypto.hmac 与标准向量一致', () async {
      final b = buildBridge();
      expect(
        await b.bridge.call('com.demo.comic', 'crypto.digest', <String, Object?>{
          'algo': 'sha256',
          'text': 'abc',
        }),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        await b.bridge.call('com.demo.comic', 'crypto.hmac', <String, Object?>{
          'algo': 'sha256',
          'key': 'key',
          'text': 'The quick brown fox jumps over the lazy dog',
        }),
        'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
      );
    });

    test('未知算法 → E_INTERNAL', () async {
      final b = buildBridge();
      await expectLater(
        b.bridge.call('com.demo.comic', 'crypto.digest', <String, Object?>{
          'algo': 'blake3',
          'text': 'abc',
        }),
        throwsA(isA<ParkError>()
            .having((ParkError e) => e.code, 'code', ErrorCode.internal)),
      );
    });

    test('log.write 进环形缓冲，最多 200 条，可导出', () async {
      final b = buildBridge();
      for (int i = 0; i < 250; i++) {
        await b.bridge.call('com.demo.comic', 'log.write', <String, Object?>{
          'level': i.isEven ? 'info' : 'warn',
          'msg': 'line-$i',
        });
      }
      final List<SourceLogEntry> logs = b.bridge.logsFor('com.demo.comic');
      expect(logs.length, 200);
      expect(logs.last.message, 'line-249');
      expect(logs.first.message, 'line-50');
      final String exported = b.bridge.exportLogs('com.demo.comic');
      expect(exported.split('\n').length, 200);
      expect(exported, contains('line-249'));
      expect(exported, contains('warn'));
    });

    test('auth.openLogin 需要宿主提供登录页；成功后 status 为已登录', () async {
      final b = buildBridge();
      await expectLater(
        b.bridge.call('com.demo.comic', 'auth.openLogin', <String, Object?>{
          'url': 'http://127.0.0.1:8787/login',
        }),
        throwsA(isA<ParkError>()
            .having((ParkError e) => e.code, 'code', ErrorCode.unsupported)),
      );
      expect(
        await b.bridge.call('com.demo.comic', 'auth.status', <String, Object?>{}),
        <String, Object?>{'loggedIn': false},
      );
    });

    test('接上登录器后 openLogin 返回 true 并记状态', () async {
      final List<Uri> opened = <Uri>[];
      final b = buildBridge(
        authLauncher: (SourcePackage pkg, Uri url) async {
          opened.add(url);
          return true;
        },
      );
      final Object? result =
          await b.bridge.call('com.demo.comic', 'auth.openLogin', <String, Object?>{
        'url': 'http://127.0.0.1:8787/login',
      });
      expect(result, isTrue);
      expect(opened.single.path, '/login');
      expect(
        await b.bridge.call('com.demo.comic', 'auth.status', <String, Object?>{}),
        <String, Object?>{'loggedIn': true},
      );
    });

    test('now 走注入时钟', () async {
      final b = buildBridge();
      b.clock.advance(const Duration(seconds: 42));
      expect(
        await b.bridge.call('com.demo.comic', 'now', <String, Object?>{}),
        b.clock.now().millisecondsSinceEpoch,
      );
    });

    test('白名单外的 API → E_UNSUPPORTED', () async {
      final b = buildBridge();
      for (final String api in <String>['eval', 'fs.read', 'socket.connect']) {
        await expectLater(
          b.bridge.call('com.demo.comic', api, <String, Object?>{}),
          throwsA(isA<ParkError>()
              .having((ParkError e) => e.code, 'code', ErrorCode.unsupported)),
          reason: api,
        );
      }
    });

    test('未 attach 的源 → E_NOTFOUND', () async {
      final b = buildBridge();
      await expectLater(
        b.bridge.call('unknown.source', 'now', <String, Object?>{}),
        throwsA(isA<ParkError>()
            .having((ParkError e) => e.code, 'code', ErrorCode.notfound)),
      );
    });

    test('rateLimit.concurrency 声明值生效（并发 1 时串行）', () async {
      final GatedTransport transport = GatedTransport();
      // 用真实时钟：假时钟会在首个事件循环轮次就把 15 s 超时判掉，
      // 而这里要验证的是「闸门没开时第二个请求还没发出」。
      final SourceBridge bridge = SourceBridge(
        clock: const SystemClock(),
        transport: transport,
      );
      final SourcePackage pkg = packageFor(
        rateLimit: <String, Object?>{'concurrency': 1, 'minIntervalMs': 150},
      );
      bridge.attach(pkg);

      final List<Future<Object?>> calls = <Future<Object?>>[
        for (int i = 0; i < 2; i++)
          bridge.call('com.demo.comic', 'fetch', <String, Object?>{
            'url': 'http://127.0.0.1:8787/feed?p=$i',
          }),
      ];
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(transport.requests.length, 1, reason: '并发 1：第二个请求排队');
      expect(transport.peak, 1);

      transport.gate.complete();
      await Future.wait<Object?>(calls);
      expect(transport.requests.length, 2);
      expect(transport.peak, 1);
    });
  });
}

/// 响应挂住直到闸门打开的传输层：用来观测并发是否被限住。
class GatedTransport implements HttpTransport {
  final Completer<void> gate = Completer<void>();
  final List<HttpRequestSpec> requests = <HttpRequestSpec>[];
  int _inFlight = 0;
  int peak = 0;

  @override
  Future<HttpResponseData> send(HttpRequestSpec spec) async {
    requests.add(spec);
    _inFlight += 1;
    if (_inFlight > peak) peak = _inFlight;
    try {
      await gate.future;
      return jsonResponse(<String, Object?>{'ok': true});
    } finally {
      _inFlight -= 1;
    }
  }

  @override
  Future<void> close() async {}
}
