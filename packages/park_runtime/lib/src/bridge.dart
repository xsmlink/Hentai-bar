/// 桥（`SourceBridge`）：插件唯一能看到的世界（`SPEC.md` 第 6 章）。
///
/// 白名单六个 API：`fetch` / `store.get|set|remove` / `crypto.digest|hmac` /
/// `log.write` / `auth.openLogin|status` / `now`。白名单外一律 `E_UNSUPPORTED`，
/// 网络请求超出 `hosts` 一律 `E_HOST`。
///
/// `fetch` 由宿主执行：只放行 http/https、只放行该源 `hosts`（**按域名，端口不参与**）、
/// 同域并发与最小间隔走 [RateLimiter]、单请求 15 s 超时、429/503 读 `Retry-After`、
/// 5xx 重试 1 次、自动带该源 Cookie 罐。
///
/// **域名切换（`SPEC.md` 7.2）**：请求前若该源有「当前域」偏好且在 `hosts` 内，就把
/// URL 的 host 换成它（**只换 host，端口 / 路径 / query / fragment 原样保留**）；
/// 传输类失败（`E_NETWORK` / `E_TIMEOUT`）连续 [kHostFailureThreshold] 次即按 `hosts`
/// 顺序切下一个域，并在**同一次 `fetch` 内重试一次**（最多重写一次域，避免把 30 s
/// 预算耗光）。白名单校验按**重写后**的 host 再做一遍，切换只可能在 `hosts` 内发生。
library;

import 'dart:io';

import 'package:park_protocol/park_protocol.dart';

import 'clock.dart';
import 'cookie_jar.dart';
import 'crypto.dart';
import 'engine.dart';
import 'host_rotation.dart';
import 'http.dart';
import 'log_buffer.dart';
import 'rate_limiter.dart';
import 'store.dart';
import 'timeouts.dart';

/// Cookie 罐工厂：每源一个罐（`SPEC.md` 5.3 独立 Cookie 罐）。
typedef CookieJarFactory = CookieJar Function(String sourceId);

/// 登录 WebView 启动器。返回值表示「登录是否成功」（成功后 Cookie 自动进罐）。
typedef AuthLauncher = Future<bool> Function(SourcePackage pkg, Uri url);

/// 一次请求里允许的方法。
const Set<String> kAllowedHttpMethods = <String>{
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
  'HEAD',
};

/// 桥里允许出现的 API 名（短名，引擎按 `{t:"bridge", api:"store.get"}` 发）。
const Set<String> kBridgeApis = <String>{
  'fetch',
  'store.get',
  'store.set',
  'store.remove',
  'crypto.digest',
  'crypto.hmac',
  'log.write',
  'auth.openLogin',
  'auth.status',
  'now',
};

/// 单个源的桥上下文。
class _SourceContext {
  _SourceContext({
    required this.pkg,
    required this.store,
    required this.jar,
    required this.log,
  });

  SourcePackage pkg;
  final SourceStore store;
  final CookieJar jar;
  final SourceLogBuffer log;
  bool loggedIn = false;

  Future<void>? hydration;

  List<String> get hosts =>
      pkg.manifest.hosts.map((String host) => host.toLowerCase()).toList();

  int get concurrency => pkg.manifest.rateLimit.concurrency;

  Duration get minInterval =>
      Duration(milliseconds: pkg.manifest.rateLimit.minIntervalMs);
}

/// 白名单桥的宿主实现。
class SourceBridge {
  SourceBridge({
    required Clock clock,
    RateLimiter? rateLimiter,
    HttpTransport? transport,
    CookieJarFactory? cookieJarFactory,
    StorePersistence? storePersistence,
    CookiePersistence? cookiePersistence,
    AuthLauncher? authLauncher,
    RetryPolicy retryPolicy = RetryPolicy.standard,
    int logCapacity = 200,
    HostRotator? hostRotator,
    HostPreferencePersistence? hostPreferencePersistence,
    void Function(String message)? log,
  })  : _clock = clock,
        _rotator = hostRotator ??
            HostRotator(
              preference: MemoryHostPreference(
                persistence: hostPreferencePersistence,
              ),
              log: log,
            ),
        _rateLimiter = rateLimiter ?? RateLimiter(clock: clock),
        _transport = transport ?? IoHttpTransport(),
        _storePersistence = storePersistence,
        _cookiePersistence = cookiePersistence,
        _cookieJarFactory = cookieJarFactory,
        _authLauncher = authLauncher,
        _retry = retryPolicy,
        _logCapacity = logCapacity,
        _log = log;

  final Clock _clock;
  final RateLimiter _rateLimiter;
  final HttpTransport _transport;
  final StorePersistence? _storePersistence;
  final CookiePersistence? _cookiePersistence;
  final CookieJarFactory? _cookieJarFactory;
  final AuthLauncher? _authLauncher;
  final HostRotator _rotator;
  final RetryPolicy _retry;
  final int _logCapacity;
  final void Function(String message)? _log;

  final Map<String, _SourceContext> _contexts = <String, _SourceContext>{};

  /// 登记/刷新一个源（`RuntimeHost` 在每次 invoke 前调用，幂等）。
  void attach(SourcePackage pkg) {
    final _SourceContext? existing = _contexts[pkg.sourceId];
    if (existing != null) {
      existing.pkg = pkg;
      return;
    }
    final CookiePersistence? cookiePersistence = _cookiePersistence;
    _contexts[pkg.sourceId] = _SourceContext(
      pkg: pkg,
      store: SourceStore(sourceId: pkg.sourceId),
      jar: _cookieJarFactory?.call(pkg.sourceId) ??
          MemoryCookieJar(
            sourceId: pkg.sourceId,
            persistence: cookiePersistence,
          ),
      log: SourceLogBuffer(capacity: _logCapacity),
    );
  }

  /// 是否已登记该源。
  bool isAttached(String sourceId) => _contexts.containsKey(sourceId);

  /// 引擎发来的一次桥调用。返回值必须是纯 JSON 可序列化。
  Future<Object?> call(
    String sourceId,
    String api,
    Map<String, Object?> args,
  ) async {
    final _SourceContext? context = _contexts[sourceId];
    if (context == null) {
      throw ParkError(
        ErrorCode.notfound,
        'source "$sourceId" is not attached to the bridge',
        sourceKey: sourceId,
      );
    }
    await _hydrate(context);
    final String name = api.startsWith('bridge.') ? api.substring(7) : api;
    if (!kBridgeApis.contains(name)) {
      throw ParkError(
        ErrorCode.unsupported,
        'bridge api "$name" is not whitelisted',
        sourceKey: sourceId,
      );
    }
    try {
      return await _dispatch(context, name, args);
    } on ParkError {
      rethrow;
    } on Object catch (error) {
      throw ParkError(
        ErrorCode.internal,
        'bridge "$name" failed: $error',
        sourceKey: sourceId,
        cause: error,
      );
    }
  }

  /// 落盘该源的 store 与 Cookie 罐（池的回收钩子调用，`SPEC.md` 5.2）。
  Future<void> flush(String sourceId) async {
    final _SourceContext? context = _contexts[sourceId];
    if (context == null) return;
    final StorePersistence? storePersistence = _storePersistence;
    if (storePersistence != null) {
      await storePersistence.save(sourceId, context.store.snapshot());
    }
    await context.jar.persist();
    await _rotator.flushPending();
    _log?.call('bridge: flushed store/cookies for "$sourceId"');
  }

  /// 域名切换器（源管理页可读「当前域 / 连续失败次数」，卸载时可 `preference.clear`）。
  HostRotator get hostRotator => _rotator;

  /// 该源的日志（设置页展示用）。
  List<SourceLogEntry> logsFor(String sourceId) =>
      _contexts[sourceId]?.log.entries ?? const <SourceLogEntry>[];

  /// 该源日志导出文本。
  String exportLogs(String sourceId) => _contexts[sourceId]?.log.export() ?? '';

  /// 该源的 store 快照（诊断/测试用）。
  Map<String, Object?>? storeSnapshot(String sourceId) =>
      _contexts[sourceId]?.store.snapshot();

  /// 该源的 Cookie 快照（诊断/测试用）。
  Map<String, String>? cookieSnapshot(String sourceId) =>
      _contexts[sourceId]?.jar.snapshot();

  /// 该源是否已登录。
  bool isLoggedIn(String sourceId) => _contexts[sourceId]?.loggedIn ?? false;

  /// 卸载源：丢掉上下文（生产还要删 Cookie / store / 缓存）。
  Future<void> detach(String sourceId) async {
    final _SourceContext? context = _contexts.remove(sourceId);
    if (context == null) return;
    await context.jar.persist();
  }

  /// 关闭传输层。
  Future<void> dispose() => _transport.close();

  // --- 分发 ---------------------------------------------------------------

  Future<Object?> _dispatch(
    _SourceContext context,
    String api,
    Map<String, Object?> args,
  ) async {
    switch (api) {
      case 'fetch':
        return _fetch(context, args);
      case 'store.get':
        return context.store.get(_requireString(args, 'key', api));
      case 'store.set':
        context.store.set(
          _requireString(args, 'key', api),
          args['value'],
        );
        return true;
      case 'store.remove':
        context.store.remove(_requireString(args, 'key', api));
        return true;
      case 'crypto.digest':
        return _digest(context, api, args);
      case 'crypto.hmac':
        return _hmac(context, api, args);
      case 'log.write':
        context.log.add(
          _clock.now(),
          args['level'] is String ? args['level']! as String : 'info',
          _requireString(args, 'msg', api),
        );
        return null;
      case 'auth.openLogin':
        return _openLogin(context, args);
      case 'auth.status':
        return <String, Object?>{'loggedIn': context.loggedIn};
      case 'now':
        return _clock.now().millisecondsSinceEpoch;
      default:
        throw ParkError(
          ErrorCode.unsupported,
          'bridge api "$api" is not whitelisted',
          sourceKey: context.pkg.sourceId,
        );
    }
  }

  // --- fetch --------------------------------------------------------------

  Future<Map<String, Object?>> _fetch(
    _SourceContext context,
    Map<String, Object?> args,
  ) async {
    final String sourceId = context.pkg.sourceId;
    final String rawUrl = _requireString(args, 'url', 'fetch');
    final Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.host.isEmpty) {
      throw ParkError(
        ErrorCode.host,
        'fetch: invalid url "$rawUrl"',
        sourceKey: sourceId,
      );
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ParkError(
        ErrorCode.host,
        'fetch: only http/https is allowed, got "${uri.scheme}"',
        sourceKey: sourceId,
      );
    }
    // 白名单按**域名**比对：端口、路径都不参与（契约 §2.1）。
    final String host = uri.host.toLowerCase();
    if (!context.hosts.contains(host)) {
      context.log.add(
        _clock.now(),
        'warn',
        'blocked request to non-whitelisted host "$host"',
      );
      throw ParkError(
        ErrorCode.host,
        'fetch: host "$host" is not in the source hosts whitelist',
        sourceKey: sourceId,
      );
    }

    final String method = args['method'] is String
        ? (args['method']! as String).toUpperCase()
        : 'GET';
    if (!kAllowedHttpMethods.contains(method)) {
      throw ParkError(
        ErrorCode.unsupported,
        'fetch: method "$method" is not allowed',
        sourceKey: sourceId,
      );
    }

    // 域名切换（`SPEC.md` 7.2）：该源有「当前域」偏好且它在白名单内时，只换 host。
    // 端口 / 路径 / query / fragment 原样保留——换的只是域名，不是整条 URL。
    final List<String> hosts = context.hosts;
    Uri target = uri;
    String targetHost = host;
    // 没有有效偏好时**不动原 URL**（P1 行为逐字节不变）。
    final String? preferred = _rotator.preferredHostFor(sourceId, hosts);
    if (preferred != null && preferred.toLowerCase() != host) {
      final Uri rewritten = _rewriteHost(uri, preferred);
      final String rewrittenHost = rewritten.host.toLowerCase();
      if (hosts.contains(rewrittenHost) && rewrittenHost != host) {
        target = rewritten;
        targetHost = rewrittenHost;
        context.log.add(
          _clock.now(),
          'info',
          'fetch: using current host "$targetHost" for "$host" (host preference)',
        );
      }
    }

    final Map<String, String> headers =
        _stringMap(args['headers'], sourceKey: sourceId, field: 'headers');
    final String? body = args['body'] is String ? args['body']! as String : null;
    final Duration timeout = _requestTimeout(args['timeoutMs']);

    int blockedAttempt = 0;
    int serverErrorAttempt = 0;
    int hostRewrites = 0;
    while (true) {
      final String? cookie = await context.jar.headerFor(target);
      final Map<String, String> effective = <String, String>{...headers};
      final bool hasCookieHeader = effective.keys
          .any((String name) => name.toLowerCase() == 'cookie');
      if (cookie != null && !hasCookieHeader) {
        effective['cookie'] = cookie;
      }

      final HttpResponseData response;
      try {
        response = await _send(
          context: context,
          uri: target,
          method: method,
          headers: effective,
          body: body,
          timeout: timeout,
          host: targetHost,
        );
      } on ParkError catch (error) {
        // 只有传输类失败代表「这个域不通」（`E_BLOCKED` / `E_AUTH` / `E_HOST` /
        // `E_PARSE` / `E_LIMIT` 换域也解决不了，不计数、不重试）。
        if (!kHostFailureCodes.contains(error.code)) rethrow;
        final String failedHost = targetHost;
        _rotator.recordFailure(sourceId, failedHost, error.code, hosts);
        await _rotator.flushPending();
        final String? next = _rotator.preferredHostFor(sourceId, hosts);
        final bool canRotate = hostRewrites < 1 &&
            next != null &&
            next.toLowerCase() != failedHost &&
            hosts.contains(next.toLowerCase());
        if (!canRotate) rethrow;
        // 同一次 fetch 内最多重写一次域：第二次仍失败就按原逻辑报错。
        final Uri rotated = _rewriteHost(target, next);
        final String rotatedHost = rotated.host.toLowerCase();
        if (rotatedHost != next.toLowerCase() || !hosts.contains(rotatedHost)) {
          rethrow;
        }
        hostRewrites += 1;
        context.log.add(
          _clock.now(),
          'warn',
          'fetch: "$failedHost" failed ${error.code.wire} '
          '${_rotator.failureThreshold} times in a row; '
          'rotating to "$rotatedHost" and retrying once',
        );
        target = rotated;
        targetHost = rotatedHost;
        continue;
      }
      await context.jar.accept(target, response.setCookie);

      final int status = response.status;
      // 「这个域活着」= 拿到了可用响应。429/503/5xx 先不算：那三种会继续重试，
      // 最终仍失败时报的是 E_NETWORK，得让它能累计到切换阈值。
      if (!isBlockedStatus(status) && !isRetriableServerError(status)) {
        _rotator.recordSuccess(sourceId);
      }
      if (isBlockedStatus(status)) {
        if (blockedAttempt >= _retry.blockedRetries) {
          throw ParkError(
            ErrorCode.blocked,
            'fetch: HTTP $status from $targetHost after '
            '${_retry.blockedRetries} retries',
            sourceKey: sourceId,
          );
        }
        final Duration wait = blockedRetryDelay(
          retryAfterHeader: response.headers['retry-after'],
          now: _clock.now(),
          attempt: blockedAttempt,
        );
        blockedAttempt += 1;
        context.log.add(
          _clock.now(),
          'warn',
          'HTTP $status from $targetHost; waiting ${wait.inMilliseconds} ms '
          '(retry $blockedAttempt/${_retry.blockedRetries})',
        );
        await _clock.sleep(wait);
        continue;
      }
      if (isRetriableServerError(status)) {
        if (serverErrorAttempt >= _retry.serverErrorRetries) {
          // 5xx 重试仍失败 → 对这个域算一次传输类失败（换到下一个域也只能
          // 等下次 fetch 生效：本次已经用掉了「最多重写一次」的额度）。
          _rotator.recordFailure(sourceId, targetHost, ErrorCode.network, hosts);
          await _rotator.flushPending();
          throw ParkError(
            ErrorCode.network,
            'fetch: HTTP $status from $targetHost after '
            '${_retry.serverErrorRetries} retry',
            sourceKey: sourceId,
          );
        }
        serverErrorAttempt += 1;
        context.log.add(
          _clock.now(),
          'warn',
          'HTTP $status from $targetHost; retrying in '
          '${_retry.serverErrorDelay.inMilliseconds} ms',
        );
        await _clock.sleep(_retry.serverErrorDelay);
        continue;
      }
      if (status == 401) {
        throw ParkError(
          ErrorCode.auth,
          'fetch: HTTP 401 from $targetHost; login required',
          sourceKey: sourceId,
        );
      }
      if (status == 403) {
        throw ParkError(
          ErrorCode.blocked,
          'fetch: HTTP 403 from $targetHost; source refused the request',
          sourceKey: sourceId,
        );
      }
      if (status >= 400 && status != 404) {
        context.log.add(
          _clock.now(),
          'warn',
          'HTTP $status from $targetHost (returned to plugin)',
        );
      }
      return response.toBridgeJson();
    }
  }

  /// 只替换 URL 的 host：scheme / 端口 / 路径 / query / fragment 全部保留。
  ///
  /// 域名字来自 manifest `hosts`（`ManifestParser` 已校验为裸主机名），
  /// 所以这里的 `replace` 不会产生非法 URI；真出问题就原样返回，让调用方走
  /// 「不切换」分支，绝不发出越界请求。
  Uri _rewriteHost(Uri uri, String host) {
    try {
      return uri.replace(host: host);
    } on Object {
      return uri;
    }
  }

  Future<HttpResponseData> _send({
    required _SourceContext context,
    required Uri uri,
    required String method,
    required Map<String, String> headers,
    required String? body,
    required Duration timeout,
    required String host,
  }) async {
    final String sourceId = context.pkg.sourceId;
    final HttpRequestSpec spec = HttpRequestSpec(
      url: uri,
      method: method,
      headers: headers,
      body: body,
      timeout: timeout,
    );
    try {
      return await _rateLimiter.run<HttpResponseData>(
        host: host,
        concurrency: context.concurrency,
        minInterval: context.minInterval,
        body: () => raceTimeout<HttpResponseData>(
          _clock,
          _transport.send(spec),
          timeout,
          onTimeout: () => ParkError(
            ErrorCode.timeout,
            'fetch: request timed out after ${timeout.inSeconds}s',
            sourceKey: sourceId,
          ),
        ),
      );
    } on ParkError {
      rethrow;
    } on SocketException catch (error) {
      throw ParkError(
        ErrorCode.network,
        'fetch: connection failed (${error.osError?.message ?? error.message})',
        sourceKey: sourceId,
        cause: error,
      );
    } on HttpException catch (error) {
      throw ParkError(
        ErrorCode.network,
        'fetch: HTTP transport failed (${error.message})',
        sourceKey: sourceId,
        cause: error,
      );
    } on HandshakeException catch (error) {
      throw ParkError(
        ErrorCode.network,
        'fetch: TLS handshake failed (${error.message})',
        sourceKey: sourceId,
        cause: error,
      );
    } on Object catch (error) {
      throw ParkError(
        ErrorCode.network,
        'fetch: request failed ($error)',
        sourceKey: sourceId,
        cause: error,
      );
    }
  }

  // --- crypto / auth ------------------------------------------------------

  Object? _digest(
    _SourceContext context,
    String api,
    Map<String, Object?> args,
  ) {
    final String algorithm = _requireString(args, 'algo', api);
    final String text = _requireString(args, 'text', api);
    final String? hex = Digests.digestHex(algorithm, text);
    if (hex == null) {
      throw ParkError(
        ErrorCode.internal,
        'crypto.digest: unsupported algorithm "$algorithm" '
        '(supported: ${kSupportedDigests.join(", ")})',
        sourceKey: context.pkg.sourceId,
      );
    }
    return hex;
  }

  Object? _hmac(
    _SourceContext context,
    String api,
    Map<String, Object?> args,
  ) {
    final String algorithm = _requireString(args, 'algo', api);
    final String key = _requireString(args, 'key', api);
    final String text = _requireString(args, 'text', api);
    final String? hex = Digests.hmacHex(algorithm, key, text);
    if (hex == null) {
      throw ParkError(
        ErrorCode.internal,
        'crypto.hmac: unsupported algorithm "$algorithm" '
        '(supported: ${kSupportedDigests.join(", ")})',
        sourceKey: context.pkg.sourceId,
      );
    }
    return hex;
  }

  Future<bool> _openLogin(
    _SourceContext context,
    Map<String, Object?> args,
  ) async {
    final String sourceId = context.pkg.sourceId;
    final AuthLauncher? launcher = _authLauncher;
    if (launcher == null) {
      throw ParkError(
        ErrorCode.unsupported,
        'auth.openLogin: this host has no login webview',
        sourceKey: sourceId,
      );
    }
    final String rawUrl = _requireString(args, 'url', 'auth.openLogin');
    final Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ParkError(
        ErrorCode.unsupported,
        'auth.openLogin: expected an http(s) url, got "$rawUrl"',
        sourceKey: sourceId,
      );
    }
    final bool loggedIn = await launcher(context.pkg, uri);
    if (loggedIn) context.loggedIn = true;
    context.log.add(
      _clock.now(),
      'info',
      'auth.openLogin($uri.host) -> loggedIn=$loggedIn',
    );
    return loggedIn;
  }

  // --- 工具 ---------------------------------------------------------------

  Future<void> _hydrate(_SourceContext context) {
    final Future<void>? existing = context.hydration;
    if (existing != null) return existing;
    final Future<void> hydration = _doHydrate(context);
    context.hydration = hydration;
    return hydration;
  }

  Future<void> _doHydrate(_SourceContext context) async {
    final StorePersistence? storePersistence = _storePersistence;
    if (storePersistence != null && context.store.keys.isEmpty) {
      final Map<String, Object?>? saved =
          await storePersistence.load(context.pkg.sourceId);
      if (saved != null) {
        saved.forEach(context.store.set);
      }
    }
    await _rotator.hydrate(context.pkg.sourceId);
    final CookieJar jar = context.jar;
    if (jar is MemoryCookieJar && jar.snapshot().isEmpty) {
      final CookiePersistence? persistence = _cookiePersistence;
      if (persistence != null) {
        final Map<String, String>? saved =
            await persistence.load(context.pkg.sourceId);
        if (saved != null) jar.restore(saved);
      }
    }
  }

  Duration _requestTimeout(Object? raw) {
    const Duration cap = kRequestTimeout;
    if (raw is int && raw > 0) {
      final Duration requested = Duration(milliseconds: raw);
      return requested < cap ? requested : cap;
    }
    return cap;
  }

  String _requireString(Map<String, Object?> args, String key, String api) {
    final Object? value = args[key];
    if (value is String) return value;
    throw ParkError(
      ErrorCode.internal,
      'bridge "$api": "$key" must be a string, got ${value.runtimeType}',
    );
  }

  Map<String, String> _stringMap(
    Object? raw, {
    required String sourceKey,
    required String field,
  }) {
    if (raw == null) return <String, String>{};
    if (raw is! Map<Object?, Object?>) {
      throw ParkError(
        ErrorCode.internal,
        'fetch: "$field" must be an object of string values',
        sourceKey: sourceKey,
      );
    }
    final Map<String, String> out = <String, String>{};
    raw.forEach((Object? key, Object? value) {
      if (value is String) out['$key'] = value;
    });
    return out;
  }
}
