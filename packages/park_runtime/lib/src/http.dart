/// `bridge.fetch` 的传输层抽象（`SPEC.md` 6 / 7.1）。
///
/// 桥统一负责：hosts 白名单、限速、重试、超时、Cookie。真正发请求的只有这一层，
/// 单测注入假实现即可模拟超时 / 429 / 5xx，不需要真的开端口。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 一次 HTTP 请求。
class HttpRequestSpec {
  const HttpRequestSpec({
    required this.url,
    required this.method,
    required this.headers,
    required this.timeout,
    this.body,
  });

  final Uri url;
  final String method;
  final Map<String, String> headers;
  final Duration timeout;
  final String? body;

  @override
  String toString() => '$method $url';
}

/// 一次 HTTP 响应（已解码为文本；插件拿到的就是 `{status, headers, text}`）。
class HttpResponseData {
  const HttpResponseData({
    required this.status,
    required this.headers,
    required this.text,
    this.setCookie = const <String>[],
  });

  final int status;
  final Map<String, String> headers;
  final String text;

  /// 原始 `Set-Cookie`（桥据此更新该源的罐）。
  final List<String> setCookie;

  Map<String, Object?> toBridgeJson() => <String, Object?>{
        'status': status,
        'headers': headers,
        'text': text,
      };
}

/// 传输层。
abstract interface class HttpTransport {
  Future<HttpResponseData> send(HttpRequestSpec spec);

  /// 关闭底层资源。
  Future<void> close();
}

/// 基于 `dart:io` 的 `HttpClient` 实现（契约要求：不引第三方 HTTP 依赖）。
class IoHttpTransport implements HttpTransport {
  IoHttpTransport({HttpClient? client})
      : _client = client ?? (HttpClient()..userAgent = null);

  final HttpClient _client;

  @override
  Future<HttpResponseData> send(HttpRequestSpec spec) async {
    final HttpClientRequest request = await _client.openUrl(spec.method, spec.url);
    request.headers.clear();
    spec.headers.forEach((String name, String value) {
      try {
        request.headers.set(name, value);
      } on Object {
        // 非法头名/值（插件写错）忽略，不因一个头失败整个请求。
      }
    });
    final String? body = spec.body;
    if (body != null) {
      final List<int> bytes = utf8.encode(body);
      request.headers.contentLength = bytes.length;
      request.add(bytes);
    }
    final HttpClientResponse response = await request.close();
    final String text = await response.transform(utf8.decoder).join();
    final Map<String, String> headers = <String, String>{};
    final List<String> setCookie = <String>[];
    response.headers.forEach((String name, List<String> values) {
      headers[name.toLowerCase()] = values.join(', ');
      if (name.toLowerCase() == 'set-cookie') {
        setCookie.addAll(values);
      }
    });
    return HttpResponseData(
      status: response.statusCode,
      headers: headers,
      text: text,
      setCookie: setCookie,
    );
  }

  @override
  Future<void> close() async {
    _client.close(force: true);
  }
}
