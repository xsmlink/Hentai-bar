import 'package:park_protocol/park_protocol.dart';

import '../../runtime/source_engine.dart';

/// 测试/演示用的引擎：不发网络、不起 WebView，按方法返回预置 JSON。
///
/// 用来验证宿主侧（`RuntimeContentSession`）的协议校验、缓存与错误映射，
/// 与真机 WebView 引擎解耦。
class FakeSourceEngine implements SourceEngine {
  FakeSourceEngine({
    this.feed,
    this.detail,
    this.chapter,
    this.search,
    this.failure,
    this.loadLatency = Duration.zero,
    this.invokeLatency = Duration.zero,
  });

  Map<String, Object?>? feed;
  Map<String, Object?>? detail;
  Map<String, Object?>? chapter;
  Map<String, Object?>? search;

  /// 非空时 `invoke` 都抛这个错误（模拟源报错）。
  ParkError? failure;

  final Duration loadLatency;
  final Duration invokeLatency;

  bool loaded = false;
  String? loadedSourceId;
  String? loadedSourceCode;
  Map<String, Object?> lastStore = const <String, Object?>{};
  final List<String> calls = <String>[];
  bool disposed = false;

  @override
  Future<void> load({
    required String sourceId,
    required String sourceCode,
    Map<String, Object?> store = const <String, Object?>{},
  }) async {
    await Future<void>.delayed(loadLatency);
    loaded = true;
    loadedSourceId = sourceId;
    loadedSourceCode = sourceCode;
    lastStore = store;
  }

  @override
  Future<Object?> invoke(String method, Map<String, Object?> params) async {
    calls.add('$method:${params['id'] ?? params['page'] ?? params['query'] ?? ''}');
    await Future<void>.delayed(invokeLatency);
    final ParkError? err = failure;
    if (err != null) throw err;
    final Map<String, Object?>? payload = switch (method) {
      kMethodFeed => feed,
      kMethodSearch => search,
      kMethodDetail => detail,
      kMethodChapter => chapter,
      _ => null,
    };
    if (payload == null) {
      throw ParkError(ErrorCode.unsupported, '源不支持 $method', method: method);
    }
    return payload;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
  }
}
