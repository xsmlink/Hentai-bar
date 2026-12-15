import 'package:park_protocol/park_protocol.dart';

import '../domain/models/content_session.dart';
import '../domain/repositories/catalog_repository.dart';
import 'runtime_content_session.dart';
import 'source_engine.dart';

/// 内容来源路由：演示作品走内置库，**已安装的真实源**走运行时引擎。
///
/// - `sourceId` 命中演示源（`src-demo-*`）→ [DemoContentSession]；
/// - 否则从源目录取脚本正文 → 建 [RuntimeContentSession]（每个源一个，懒加载、可复用）；
/// - 脚本不存在（没装/被卸载）→ `E_NOTFOUND`，提示先装源。
class RoutingContentSession implements ContentSession {
  RoutingContentSession({
    required ContentSession demoSession,
    required this.catalog,
    required this.engineFactory,
    // 默认没有任何演示源：App 只认真实的已安装源。
    Set<String> demoSourceIds = const <String>{},
  })  : _demo = demoSession,
        _demoIds = demoSourceIds;

  final ContentSession _demo;
  final CatalogRepository catalog;
  final SourceEngine Function() engineFactory;
  final Set<String> _demoIds;

  final Map<String, RuntimeContentSession> _sessions = <String, RuntimeContentSession>{};
  final Map<String, Future<RuntimeContentSession>> _loading =
      <String, Future<RuntimeContentSession>>{};

  bool isDemo(String sourceId) => _demoIds.contains(sourceId);

  Future<RuntimeContentSession> _sessionFor(String sourceId) {
    final RuntimeContentSession? ready = _sessions[sourceId];
    if (ready != null) return Future<RuntimeContentSession>.value(ready);
    return _loading.putIfAbsent(sourceId, () async {
      final String? script = await catalog.scriptOf(sourceId);
      if (script == null || script.isEmpty) {
        throw ParkError(
          ErrorCode.notfound,
          '这个源还没安装，先去「源与插件」装一下',
          sourceKey: sourceId,
        );
      }
      final RuntimeContentSession session = RuntimeContentSession(
        engine: engineFactory(),
        sourceId: sourceId,
        sourceCode: script,
        // Venera 索引目前只有漫画源；以后按 manifest 给（小说/视频源）
        mediaKinds: const <MediaKind>{MediaKind.comic},
      );
      _sessions[sourceId] = session;
      return session;
    });
  }

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) {
    if (isDemo(sourceId)) return _demo.loadDetail(sourceId, workId);
    return _sessionFor(sourceId).then((RuntimeContentSession s) => s.loadDetail(sourceId, workId));
  }

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) {
    if (isDemo(sourceId)) return _demo.loadChapter(sourceId, chapterId);
    return _sessionFor(sourceId).then((RuntimeContentSession s) => s.loadChapter(sourceId, chapterId));
  }

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) {
    if (isDemo(sourceId)) return _demo.feed(sourceId, cursor: cursor);
    return _sessionFor(sourceId)
        .then((RuntimeContentSession s) => s.feed(sourceId, cursor: cursor));
  }

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) {
    if (isDemo(sourceId)) return _demo.search(sourceId, query, page: page);
    return _sessionFor(sourceId)
        .then((RuntimeContentSession s) => s.search(sourceId, query, page: page));
  }

  /// 释放所有已建的运行时（源卸载/退出时）。
  Future<void> dispose() async {
    for (final RuntimeContentSession s in _sessions.values) {
      await s.dispose();
    }
    _sessions.clear();
    _loading.clear();
  }
}
