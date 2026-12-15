import 'package:park_protocol/park_protocol.dart';

import '../domain/models/content_session.dart';
import 'source_engine.dart';

/// 用真实运行时引擎（WebView / Node）提供详情与章节。
///
/// 职责边界（`SPEC.md` 5.4）：
/// - 引擎返回的 JSON **一律不信**，先过 `Schema.validate`，失败抛 `E_PARSE`；
/// - 章节内容与作品元数据分开缓存，章节只依赖 `chapter({id})`；
/// - 引擎没就绪（还在 load）时，调用排队等它。
class RuntimeContentSession implements ContentSession {
  RuntimeContentSession({
    required SourceEngine engine,
    required this.sourceId,
    required this.sourceCode,
    required Set<MediaKind> mediaKinds,
  })  : _engine = engine,
        _kinds = mediaKinds,
        _ready = engine.load(sourceId: sourceId, sourceCode: sourceCode);

  final SourceEngine _engine;
  final String sourceId;

  /// 源脚本正文（Venera `ComicSource` 或 Park `main.js`）。
  final String sourceCode;
  final Set<MediaKind> _kinds;
  final Future<void> _ready;

  final Map<String, WorkDetail> _details = <String, WorkDetail>{};

  Set<MediaKind> get mediaKinds => _kinds;

  Future<Validated> _invoke(String method, Map<String, Object?> params) async {
    await _ready;
    final Object? raw = await _engine.invoke(method, params);
    // 校验失败会抛 E_PARSE（带字段路径），UI 只显示人话。
    return Schema.validate(method, declaredKinds: _kinds, data: raw);
  }

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async {
    final WorkDetail? cached = _details[workId];
    if (cached != null) return cached;

    final Validated validated = await _invoke(kMethodDetail, <String, Object?>{'id': workId});
    final DetailResult detail = validated.detail!;
    final WorkDetail result = WorkDetail(
      sourceId: this.sourceId,
      work: detail.work,
      chapters: detail.chapters,
    );
    _details[workId] = result;
    return result;
  }

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async {
    final Validated validated = await _invoke(kMethodChapter, <String, Object?>{'id': chapterId});
    final ChapterPayload payload = validated.chapter!;

    // 章节元数据来自 detail 缓存；没有就先找（Venera 的 id 形如 `<comicId>/<epId>`）。
    final int slash = chapterId.indexOf('/');
    final String comicId = slash > 0 ? chapterId.substring(0, slash) : '';
    Chapter? meta;
    if (comicId.isNotEmpty) {
      try {
        final WorkDetail detail = await loadDetail(sourceId, comicId);
        for (final Chapter c in detail.chapters) {
          if (c.id == chapterId) {
            meta = c;
            break;
          }
        }
      } on ParkError {
        meta = null;
      }
    }
    return ChapterContent(
      chapter: meta ??
          Chapter(
            id: chapterId,
            title: payload is NovelPayload && payload.title != null ? payload.title! : chapterId,
            index: 1,
          ),
      payload: payload,
    );
  }

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async {
    final Validated validated = await _invoke(
      kMethodFeed,
      <String, Object?>{'cursor': ?cursor},
    );
    return validated.feed!.items;
  }

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async {
    final Validated validated = await _invoke(
      kMethodSearch,
      <String, Object?>{'query': query, 'page': page},
    );
    return validated.feed!.items;
  }

  /// 释放引擎（源被卸载 / 版本更新时调用）。
  Future<void> dispose() => _engine.dispose();
}
