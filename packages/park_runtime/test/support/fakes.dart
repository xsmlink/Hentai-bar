/// 单测共用的假件：假引擎、假传输层、假内存探针、manifest 构造器。
library;

import 'dart:async';
import 'dart:convert';

import 'package:park_protocol/park_protocol.dart';
import 'package:park_runtime/park_runtime.dart';

// --- manifest / 源包 -------------------------------------------------------

/// 把短名归一成合法的反向域名 id（`ManifestParser` 要求至少两段）。
String testId(String short) => short.contains('.') ? short : 'com.demo.$short';

/// 造一份能过 [ManifestParser] 的 manifest。
Manifest manifestFor({
  String id = 'com.demo.comic',
  String name = 'Demo',
  List<String> hosts = const <String>['127.0.0.1'],
  List<String> mediaKind = const <String>['comic'],
  Map<String, Object?>? capabilities,
  Map<String, Object?>? rateLimit,
  bool feed = true,
  bool search = true,
  bool detail = true,
  bool chapter = true,
}) {
  final Map<String, Object?> json = <String, Object?>{
    'id': id,
    'name': name,
    'version': '1.0.0',
    'apiVersion': 1,
    'mediaKind': mediaKind,
    'entry': 'main.js',
    'hosts': hosts,
    'capabilities': capabilities ??
        <String, Object?>{
          'feed': feed,
          'search': search,
          'detail': detail,
          'chapter': chapter,
        },
    if (rateLimit != null) 'rateLimit': rateLimit,
  };
  return ManifestParser.parse(json);
}

SourcePackage packageFor({
  String id = 'com.demo.comic',
  List<String> hosts = const <String>['127.0.0.1'],
  List<String> mediaKind = const <String>['comic'],
  Map<String, Object?>? rateLimit,
  bool feed = true,
  bool search = true,
  bool detail = true,
  bool chapter = true,
}) =>
    SourcePackage(
      sourceId: testId(id),
      dir: '/tmp/park/${testId(id)}',
      manifest: manifestFor(
        id: testId(id),
        hosts: hosts,
        mediaKind: mediaKind,
        rateLimit: rateLimit,
        feed: feed,
        search: search,
        detail: detail,
        chapter: chapter,
      ),
    );

// --- 合法的返回体 ---------------------------------------------------------

Map<String, Object?> workJson({
  required String id,
  String title = 'Work',
  String mediaKind = 'comic',
}) =>
    <String, Object?>{
      'id': id,
      'title': title,
      'tags': <Object?>[],
      'mediaKind': mediaKind,
    };

Map<String, Object?> feedData({
  String? next,
  int items = 2,
  String mediaKind = 'comic',
}) =>
    <String, Object?>{
      'items': <Object?>[
        for (int i = 0; i < items; i++)
          workJson(id: 'comic-$i', mediaKind: mediaKind),
      ],
      'next': next,
    };

Map<String, Object?> detailData({int chapters = 2}) => <String, Object?>{
      'work': workJson(id: 'comic-1', title: '详情作品'),
      'chapters': <Object?>[
        for (int i = 1; i <= chapters; i++)
          <String, Object?>{'id': 'comic-1-c$i', 'title': '第$i话', 'index': i},
      ],
    };

Map<String, Object?> comicChapterData() => <String, Object?>{
      'kind': 'comic',
      'pages': <Object?>[
        <String, Object?>{'url': 'http://127.0.0.1:8787/img/1.png'},
      ],
    };

Map<String, Object?> novelChapterData() => <String, Object?>{
      'kind': 'novel',
      'format': 'text',
      'content': '正文内容',
    };

Map<String, Object?> videoChapterData() => <String, Object?>{
      'kind': 'video',
      'streams': <Object?>[
        <String, Object?>{
          'url': 'http://127.0.0.1:8787/media/master.m3u8',
          'type': 'hls',
        },
      ],
    };

/// 引擎成功返回的信封。
String okEnvelope(Object? data) => jsonEncode(<String, Object?>{
      'ok': true,
      'data': data,
    });

/// 引擎失败返回的信封。
String errEnvelope(String code, [String message = 'boom']) =>
    jsonEncode(<String, Object?>{
      'ok': false,
      'error': <String, Object?>{'code': code, 'message': message},
    });

// --- 假引擎 ---------------------------------------------------------------

typedef InvokeHandler = Future<String> Function(
  String method,
  Map<String, Object?> params,
);

/// 默认行为：按方法返回合法返回体。
Future<String> defaultInvoke(String method, Map<String, Object?> params) async {
  switch (method) {
    case 'feed':
    case 'search':
      return okEnvelope(feedData(next: '2'));
    case 'detail':
      return okEnvelope(detailData());
    case 'chapter':
      return okEnvelope(comicChapterData());
    default:
      return errEnvelope('E_UNSUPPORTED', 'unknown method $method');
  }
}

class FakeEngine implements EngineInstance {
  FakeEngine({required this.sourceId, InvokeHandler? handler})
      : handler = handler ?? defaultInvoke;

  final String sourceId;
  InvokeHandler handler;

  final List<String> calls = <String>[];
  final List<Map<String, Object?>> callParams = <Map<String, Object?>>[];
  int disposeCount = 0;

  @override
  Future<String> invoke(String method, Map<String, Object?> params) {
    calls.add(method);
    callParams.add(params);
    return handler(method, params);
  }

  @override
  Future<void> dispose() async {
    disposeCount += 1;
  }
}

/// 假工厂：记录创建次数、并发创建峰值、每个实例。
class FakeEngineFactory implements EngineFactory {
  FakeEngineFactory({this.handlerFor, this.createDelay});

  InvokeHandler Function(SourcePackage pkg)? handlerFor;

  /// 模拟「启动实例要时间」；同源并发调用若没有排队会在这里暴露。
  final Duration? createDelay;

  final List<FakeEngine> engines = <FakeEngine>[];
  final Map<String, int> createsBySource = <String, int>{};
  int createCount = 0;
  int _inFlightCreates = 0;
  int peakConcurrentCreates = 0;

  int get disposedCount =>
      engines.fold<int>(0, (int sum, FakeEngine e) => sum + e.disposeCount);

  FakeEngine engineFor(String sourceId) =>
      engines.lastWhere((FakeEngine e) => e.sourceId == sourceId);

  @override
  Future<EngineInstance> create(SourcePackage pkg) async {
    createCount += 1;
    createsBySource[pkg.sourceId] = (createsBySource[pkg.sourceId] ?? 0) + 1;
    _inFlightCreates += 1;
    if (_inFlightCreates > peakConcurrentCreates) {
      peakConcurrentCreates = _inFlightCreates;
    }
    if (createDelay != null) {
      await Future<void>.delayed(createDelay!);
    } else {
      await Future<void>.delayed(Duration.zero);
    }
    _inFlightCreates -= 1;
    final FakeEngine engine = FakeEngine(
      sourceId: pkg.sourceId,
      handler: handlerFor?.call(pkg),
    );
    engines.add(engine);
    return engine;
  }
}

// --- 假内存探针 -----------------------------------------------------------

class MutableMemoryProbe implements MemoryProbe {
  MutableMemoryProbe([this.bytes = 0]);

  int bytes;
  int reads = 0;

  @override
  Future<int> currentBytes() async {
    reads += 1;
    return bytes;
  }
}

// --- 假 HTTP 传输层 -------------------------------------------------------

typedef ResponseScript = Future<HttpResponseData> Function(HttpRequestSpec spec);

HttpResponseData jsonResponse(
  Object? body, {
  int status = 200,
  Map<String, String> headers = const <String, String>{},
  List<String> setCookie = const <String>[],
}) =>
    HttpResponseData(
      status: status,
      headers: headers,
      text: jsonEncode(body),
      setCookie: setCookie,
    );

/// 按脚本依次返回响应；脚本用完后重复最后一条。
class ScriptedHttpTransport implements HttpTransport {
  ScriptedHttpTransport(this.script);

  final List<ResponseScript> script;
  final List<HttpRequestSpec> requests = <HttpRequestSpec>[];
  bool closed = false;

  @override
  Future<HttpResponseData> send(HttpRequestSpec spec) {
    final int index = requests.length;
    requests.add(spec);
    if (script.isEmpty) throw StateError('empty script');
    final ResponseScript step =
        script[index < script.length ? index : script.length - 1];
    return step(spec);
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

/// 永不应答（模拟挂住的连接）。
Future<HttpResponseData> neverRespond(HttpRequestSpec spec) =>
    Completer<HttpResponseData>().future;

/// 立即返回固定响应。
ResponseScript always(HttpResponseData response) =>
    (HttpRequestSpec spec) async => response;

/// 抛异常（模拟 DNS / TLS 失败）。
ResponseScript throwing(Object error) => (HttpRequestSpec spec) async => throw error;
