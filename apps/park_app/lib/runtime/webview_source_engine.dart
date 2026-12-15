import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:park_protocol/park_protocol.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'source_diagnostics.dart';
import 'source_engine.dart';

/// Android 侧的源运行时：无头 WebView 里跑「适配器 + 源脚本」（`SPEC.md` 5.1 的 WebView 方案）。
///
/// 与桌面 Node 引擎（`harness/engine.js`）保持同一套语义：一次 `invoke` 一条 JSON，
/// 源里的 `bridge.fetch` / `bridge.store` 通过 JS 通道回宿主执行。
///
/// 已知边界（真机验证项，登记在 docs/p3-notes.md）：
/// - 网络白名单：Venera 源不声明 `hosts`，这里按「http/https 放行 + 逐源记录访问过的域」
///   处理，源管理页可展示；要收紧必须给源加 hosts 声明；
/// - 无头 WebView 的内存占用按实例算，池化/回收沿用 SPEC 5.2 的参数。
class WebViewSourceEngine implements SourceEngine {
  WebViewSourceEngine({this.log, this.diagnostics});

  final void Function(String message)? log;

  /// 运行时诊断（访问过的域 / 日志 / 最近错误），给源管理页展示。
  final SourceDiagnostics? diagnostics;

  WebViewController? _controller;
  final Map<String, Object?> _store = <String, Object?>{};
  final Set<String> visitedHosts = <String>{};
  bool _disposed = false;
  String? _sourceId;

  @override
  Future<void> load({
    required String sourceId,
    required String sourceCode,
    Map<String, Object?> store = const <String, Object?>{},
  }) async {
    _sourceId = sourceId;
    _store
      ..clear()
      ..addAll(store);

    final Completer<void> pageReady = Completer<void>();
    final WebViewController controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (String _) {
          if (!pageReady.isCompleted) pageReady.complete();
        },
        onWebResourceError: (WebResourceError error) {
          if (!pageReady.isCompleted) pageReady.complete();
        },
      ))
      ..addJavaScriptChannel(
        'ParkBridge',
        onMessageReceived: (JavaScriptMessage message) => _onBridge(message.message),
      );
    _controller = controller;
    await controller.loadHtmlString('<!doctype html><html><head><meta charset="utf-8"></head><body></body></html>');
    await pageReady.future.timeout(const Duration(seconds: 15));

    // 1) 宿主 shim  2) 适配器  3) 源脚本  4) 注册
    await _eval(_bootstrapJs(_store));
    await _eval(await rootBundle.loadString('assets/venera_adapter.js'));

    // Hentai-Park 格式（Park.register + Park.html/crypto/utils）需要他们自己的运行时（AGPL-3.0），
    // 当前引擎只跑 Venera ComicSource；这里给明确结论，而不是让用户看到一句 Parse 错。
    if (!sourceCode.contains('extends ComicSource') && sourceCode.contains('Park.register')) {
      throw ParkError(
        ErrorCode.unsupported,
        '这个源是 HentaiPark 格式（Park.register），当前运行时只支持 Venera 格式。'
        '见 docs/park-format-sources.md 里的三种接法。',
        sourceKey: sourceId,
      );
    }
    final RegExpMatch? classMatch =
        RegExp(r'class\s+([A-Za-z_$][\w$]*)\s+extends\s+ComicSource\b').firstMatch(sourceCode);
    if (classMatch == null) {
      throw ParkError(ErrorCode.parse, '源脚本里没有 "class X extends ComicSource"', sourceKey: sourceId);
    }
    await _eval(sourceCode);
    await _eval(
      'globalThis.__venera.registerVeneraSource(typeof ${classMatch.group(1)} !== "undefined" ? ${classMatch.group(1)} : null);',
    );
    log?.call('源已装载：$sourceId（Venera ComicSource）');
    diagnostics?.log(sourceId, '源已装载（Venera ComicSource）');
  }

  @override
  Future<Object?> invoke(String method, Map<String, Object?> params) async {
    if (_disposed || _controller == null) {
      throw EngineUnavailable('源运行时未就绪');
    }
    try {
    final String raw = await _eval(
      'JSON.stringify(await globalThis.__invoke(${jsonEncode(method)}, ${jsonEncode(params)}))',
    );
    final Object? decoded = raw.isEmpty ? null : jsonDecode(raw);
    if (decoded is Map && decoded['error'] != null) {
      throw ParkError.fromJson(decoded['error'], method: method);
    }
    if (decoded is Map && decoded['ok'] == true) return decoded['data'];
    throw ParkError(ErrorCode.internal, '运行时返回了无法识别的结果', method: method);
    } on ParkError catch (e) {
      final String? id = _sourceId;
      if (id != null) diagnostics?.error(id, e);
      rethrow;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _controller = null;
  }

  /// 返回 JS 的可序列化结果；`runJavaScriptReturningResult` 会把字符串再包一层引号。
  Future<String> _eval(String js) async {
    final dynamic result = await _controller!.runJavaScriptReturningResult('(async () => { $js })()');
    final String text = result?.toString() ?? '';
    if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
      return jsonDecode(text) as String;
    }
    if (text == 'null') return '';
    return text;
  }

  // ---------------------------------------------------------------- 桥

  Future<void> _onBridge(String message) async {
    Map<String, Object?> call;
    try {
      call = (jsonDecode(message) as Map).cast<String, Object?>();
    } catch (_) {
      return;
    }
    final String id = '${call['id'] ?? ''}';
    final String api = '${call['api']}';
    final Map<String, Object?> args =
        (call['args'] as Map?)?.cast<String, Object?>() ?? <String, Object?>{};
    Map<String, Object?> result;
    try {
      final Object? value = await _handle(api, args);
      result = <String, Object?>{'ok': true, 'result': value};
    } on ParkError catch (e) {
      result = <String, Object?>{'ok': false, 'error': e.toJson()};
    } catch (e) {
      result = <String, Object?>{
        'ok': false,
        'error': ParkError(ErrorCode.internal, '$api 失败：$e').toJson(),
      };
    }
    // 把结果回调给 JS 侧等待的 Promise
    try {
      await _controller?.runJavaScript('globalThis.__bridgeResolve(${jsonEncode(id)}, ${jsonEncode(result)});');
    } catch (_) {
      // 页面已销毁
    }
  }

  Future<Object?> _handle(String api, Map<String, Object?> args) async {
    switch (api) {
      case 'fetch':
        final String url = '${args['url']}';
        final Uri uri = Uri.parse(url);
        if (uri.scheme != 'http' && uri.scheme != 'https') {
          throw ParkError(ErrorCode.host, '只允许 http/https：$url');
        }
        visitedHosts.add(uri.host);
        final String? sid = _sourceId;
        if (sid != null) diagnostics?.host(sid, uri.host);
        final HttpClient client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
        try {
          final HttpClientRequest req = await client.openUrl(
            (args['method'] ?? 'GET').toString().toUpperCase(),
            uri,
          );
          final Map<String, Object?> headers =
              (args['headers'] as Map?)?.cast<String, Object?>() ?? <String, Object?>{};
          headers.forEach((String k, Object? v) {
            if (v != null) req.headers.set(k, '$v');
          });
          final Object? body = args['body'];
          if (body != null) req.write(body);
          final HttpClientResponse res = await req.close().timeout(const Duration(seconds: 15));
          final String text = await utf8.decoder.bind(res).join();
          final Map<String, String> outHeaders = <String, String>{};
          res.headers.forEach((String name, List<String> values) {
            outHeaders[name] = values.join(',');
          });
          return <String, Object?>{'status': res.statusCode, 'headers': outHeaders, 'text': text};
        } on SocketException catch (e) {
          throw ParkError(ErrorCode.network, '网络不可达：${e.message}');
        } on TimeoutException {
          throw ParkError(ErrorCode.timeout, '请求超时（15s）');
        } finally {
          client.close(force: true);
        }
      case 'store.get':
        return _store['${args['key']}'];
      case 'store.set':
        _store['${args['key']}'] = args['value'];
        return true;
      case 'store.remove':
        _store.remove('${args['key']}');
        return true;
      case 'log.write':
        log?.call('[${args['level']}] ${args['msg']}');
        final String? sid = _sourceId;
        if (sid != null) diagnostics?.log(sid, '[${args['level']}] ${args['msg']}');
        return null;
      case 'now':
        return DateTime.now().millisecondsSinceEpoch;
      default:
        throw ParkError(ErrorCode.unsupported, '桥不支持 $api');
    }
  }

  String _bootstrapJs(Map<String, Object?> store) => '''
globalThis.__parkStoreData = ${jsonEncode(store)};
globalThis.__seq = 0;
globalThis.__waiters = {};
globalThis.__bridgeResolve = function (id, payload) {
  var w = globalThis.__waiters[id];
  if (w) { delete globalThis.__waiters[id]; w(payload); }
};
globalThis.__call = function (api, args) {
  return new Promise(function (resolve, reject) {
    var id = String(++globalThis.__seq);
    globalThis.__waiters[id] = function (payload) {
      if (payload && payload.ok) resolve(payload.result);
      else reject(Object.assign(new Error((payload && payload.error && payload.error.message) || api),
        { code: (payload && payload.error && payload.error.code) || 'E_INTERNAL' }));
    };
    window.ParkBridge.postMessage(JSON.stringify({ id: id, api: api, args: args || {} }));
  });
};
globalThis.bridge = {
  fetch: function (o) { return globalThis.__call('fetch', o); },
  store: {
    get: function (k) { return globalThis.__call('store.get', { key: k }); },
    set: function (k, v) { return globalThis.__call('store.set', { key: k, value: v }); },
    remove: function (k) { return globalThis.__call('store.remove', { key: k }); }
  },
  log: { write: function (level, msg) { return globalThis.__call('log.write', { level: level, msg: msg }); } },
  now: function () { return globalThis.__call('now', {}); }
};
globalThis.__parkStore = {
  load: function (k) { var v = globalThis.__parkStoreData[k]; return v === undefined ? null : v; },
  save: function (k, v) { globalThis.__parkStoreData[k] = v; globalThis.bridge.store.set(k, v); return v; },
  remove: function (k) { delete globalThis.__parkStoreData[k]; globalThis.bridge.store.remove(k); return true; }
};
globalThis.Source = { register: function (h) { globalThis.__handlers = h; } };
globalThis.__invoke = async function (method, params) {
  try {
    var h = globalThis.__handlers || {};
    var fn = h[method];
    if (!fn) return { error: { code: 'E_UNSUPPORTED', message: '未实现 ' + method } };
    var data = await fn(params || {});
    return { ok: true, data: data };
  } catch (e) {
    var code = (e && e.code) || 'E_INTERNAL';
    var msg = (e && e.message) ? String(e.message) : String(e);
    return { error: { code: code, message: msg } };
  }
};
''';
}
