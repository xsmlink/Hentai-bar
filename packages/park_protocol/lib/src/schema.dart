/// 四方法返回形状校验（`SPEC.md` 4.2 / 4.3 / 5.4 / 附录 B）。
///
/// 纪律：**宿主不信任插件自检**，所有形状都在这里判。校验失败一律 `E_PARSE`，
/// message 必须写清「哪个字段、期望什么、实际什么」——这是插件作者唯一的调试线索。
library;

import 'dart:convert';

import 'errors.dart';
import 'limits.dart';
import 'manifest.dart';
import 'models.dart';

/// 协议校验入口。
abstract final class Schema {
  /// 按方法名校验返回体。
  ///
  /// - `feed` / `search` → [FeedPage]
  /// - `detail` → [DetailResult]
  /// - `chapter` → 三种 [ChapterPayload] 之一
  ///
  /// 失败抛 [ParkError]：形状问题 `E_PARSE`，体积问题 `E_LIMIT`。
  static Validated validate(
    String method, {
    required Set<MediaKind> declaredKinds,
    required Object? data,
  }) {
    if (data is! Map) {
      throw _fail(method, '(root)', 'expected object, got ${_typeName(data)}');
    }
    if (declaredKinds.isEmpty) {
      throw ParkError(
        ErrorCode.parse,
        'source declares no mediaKind',
        method: method,
      );
    }
    _checkResultBytes(method, data);
    return switch (method) {
      kMethodFeed || kMethodSearch => FeedValidated(
          method,
          _feedPage(method, data, declaredKinds, root: method),
        ),
      kMethodDetail => DetailValidated(method, _detail(method, data, declaredKinds)),
      kMethodChapter => ChapterValidated(method, _chapter(method, data, declaredKinds)),
      _ => throw ParkError(
          ErrorCode.unsupported,
          'unknown method "$method"',
          method: method,
        ),
    };
  }

  /// 入参体积检查（≤ 64 KB），由 `RuntimeHost` 在调用前执行。
  static void checkParams(String method, Map<String, Object?> params) {
    final int bytes = utf8.encode(jsonEncode(params)).length;
    if (bytes > kMaxParamsBytes) {
      throw ParkError(
        ErrorCode.limit,
        'params too large: ${_kb(bytes)} > ${_kb(kMaxParamsBytes)}',
        method: method,
      );
    }
  }

  /// 返回体体积检查（≤ 2 MB）。
  static void checkResult(String method, Object? data) => _checkResultBytes(method, data);

  // --- 各方法 -------------------------------------------------------------

  static void _checkResultBytes(String method, Object? data) {
    int bytes;
    try {
      bytes = utf8.encode(jsonEncode(data)).length;
    } on JsonUnsupportedObjectError catch (e) {
      throw ParkError(
        ErrorCode.parse,
        '(root): expected JSON-serializable value, got ${e.unsupportedObject.runtimeType}',
        method: method,
      );
    }
    if (bytes > kMaxResultBytes) {
      throw ParkError(
        ErrorCode.limit,
        'result too large: ${_kb(bytes)} > ${_kb(kMaxResultBytes)}; page the result',
        method: method,
      );
    }
  }

  static FeedPage _feedPage(
    String method,
    Map<Object?, Object?> data,
    Set<MediaKind> declaredKinds, {
    required String root,
  }) {
    final Object? itemsRaw = data['items'];
    if (itemsRaw is! List) {
      throw _fail(method, '$root.items', 'expected array of Work, got ${_typeName(itemsRaw)}');
    }
    if (itemsRaw.length > kMaxFeedItems) {
      throw ParkError(
        ErrorCode.limit,
        '$root.items: expected ≤$kMaxFeedItems items, got ${itemsRaw.length}',
        method: method,
      );
    }
    final List<Work> items = <Work>[
      for (int i = 0; i < itemsRaw.length; i++)
        _work(method, itemsRaw[i], declaredKinds, path: '$root.items[$i]'),
    ];

    final Object? nextRaw = data['next'];
    if (nextRaw != null && nextRaw is! String) {
      throw _fail(method, '$root.next', 'expected string cursor or null, got ${_typeName(nextRaw)}');
    }
    return FeedPage(
      items: items,
      next: nextRaw as String?,
      raw: _rawMap(data),
    );
  }

  static DetailResult _detail(String method, Map<Object?, Object?> data, Set<MediaKind> declaredKinds) {
    final Object? workRaw = data['work'];
    if (workRaw is! Map) {
      throw _fail(method, 'detail.work', 'expected object, got ${_typeName(workRaw)}');
    }
    final Work work = _work(method, workRaw, declaredKinds, path: 'detail.work');

    final Object? chaptersRaw = data['chapters'];
    if (chaptersRaw is! List) {
      throw _fail(method, 'detail.chapters', 'expected array of Chapter, got ${_typeName(chaptersRaw)}');
    }
    if (chaptersRaw.length > kMaxChapters) {
      throw ParkError(
        ErrorCode.limit,
        'detail.chapters: expected ≤$kMaxChapters chapters, got ${chaptersRaw.length}',
        method: method,
      );
    }
    final List<Chapter> chapters = <Chapter>[];
    int lastIndex = 0;
    for (int i = 0; i < chaptersRaw.length; i++) {
      final Chapter chapter = _chapterItem(method, chaptersRaw[i], path: 'detail.chapters[$i]');
      if (chapter.index < lastIndex) {
        throw _fail(
          method,
          'detail.chapters[$i].index',
          'expected ascending order (previous index $lastIndex), got ${chapter.index}',
        );
      }
      lastIndex = chapter.index;
      chapters.add(chapter);
    }
    return DetailResult(work: work, chapters: chapters, raw: _rawMap(data));
  }

  static ChapterPayload _chapter(String method, Map<Object?, Object?> data, Set<MediaKind> declaredKinds) {
    final Object? kindRaw = data['kind'];
    final MediaKind? kind = kindRaw is String ? MediaKind.byWire(kindRaw) : null;
    if (kind == null) {
      throw _fail(method, 'chapter.kind', 'expected "comic"|"novel"|"video", got ${_show(kindRaw)}');
    }
    if (!declaredKinds.contains(kind)) {
      throw _fail(
        method,
        'chapter.kind',
        'declared mediaKind is [${declaredKinds.map((MediaKind k) => k.wire).join(', ')}], got "${kind.wire}"',
      );
    }
    return switch (kind) {
      MediaKind.comic => _comic(method, data),
      MediaKind.novel => _novel(method, data),
      MediaKind.video => _video(method, data),
    };
  }

  static ComicPayload _comic(String method, Map<Object?, Object?> data) {
    final Object? pagesRaw = data['pages'];
    if (pagesRaw is! List) {
      throw _fail(method, 'chapter.pages', 'expected array of pages, got ${_typeName(pagesRaw)}');
    }
    if (pagesRaw.isEmpty) {
      throw _fail(method, 'chapter.pages', 'expected at least one page, got empty array');
    }
    final List<ComicPage> pages = <ComicPage>[];
    for (int i = 0; i < pagesRaw.length; i++) {
      final String path = 'chapter.pages[$i]';
      final Object? p = pagesRaw[i];
      if (p is! Map) {
        throw _fail(method, path, 'expected object {url, headers?, width?, height?}, got ${_typeName(p)}');
      }
      final String url = _string(method, p['url'], '$path.url', required: true)!;
      pages.add(ComicPage(
        url: url,
        headers: _headers(method, p['headers'], '$path.headers'),
        width: _optionalInt(method, p['width'], '$path.width'),
        height: _optionalInt(method, p['height'], '$path.height'),
      ));
    }
    return ComicPayload(pages: pages, raw: _rawMap(data));
  }

  static NovelPayload _novel(String method, Map<Object?, Object?> data) {
    final Object? formatRaw = data['format'];
    if (formatRaw != 'text' && formatRaw != 'html') {
      throw _fail(method, 'chapter.format', 'expected "text"|"html", got ${_show(formatRaw)}');
    }
    final String content = _string(method, data['content'], 'chapter.content', required: true)!;
    final int bytes = utf8.encode(content).length;
    if (bytes > kMaxNovelContentBytes) {
      throw ParkError(
        ErrorCode.limit,
        'chapter.content: ${_kb(bytes)} > ${_kb(kMaxNovelContentBytes)}; split the chapter',
        method: method,
      );
    }
    return NovelPayload(
      format: formatRaw! as String,
      content: content,
      title: _string(method, data['title'], 'chapter.title'),
      raw: _rawMap(data),
    );
  }

  static VideoPayload _video(String method, Map<Object?, Object?> data) {
    final Object? streamsRaw = data['streams'];
    if (streamsRaw is! List) {
      throw _fail(method, 'chapter.streams', 'expected array of streams, got ${_typeName(streamsRaw)}');
    }
    if (streamsRaw.isEmpty) {
      throw _fail(method, 'chapter.streams', 'expected at least one stream, got empty array');
    }
    final List<VideoStream> streams = <VideoStream>[];
    for (int i = 0; i < streamsRaw.length; i++) {
      final String path = 'chapter.streams[$i]';
      final Object? s = streamsRaw[i];
      if (s is! Map) {
        throw _fail(method, path, 'expected object {url, type, ...}, got ${_typeName(s)}');
      }
      final String url = _string(method, s['url'], '$path.url', required: true)!;
      final Object? type = s['type'];
      if (type != 'hls' && type != 'dash' && type != 'mp4') {
        throw _fail(method, '$path.type', 'expected "hls"|"dash"|"mp4", got ${_show(type)}');
      }
      final List<Subtitle> subtitles = <Subtitle>[];
      final Object? subsRaw = s['subtitles'];
      if (subsRaw != null) {
        if (subsRaw is! List) {
          throw _fail(method, '$path.subtitles', 'expected array, got ${_typeName(subsRaw)}');
        }
        for (int j = 0; j < subsRaw.length; j++) {
          final String sp = '$path.subtitles[$j]';
          final Object? sub = subsRaw[j];
          if (sub is! Map) {
            throw _fail(method, sp, 'expected object {url, lang}, got ${_typeName(sub)}');
          }
          subtitles.add(Subtitle(
            url: _string(method, sub['url'], '$sp.url', required: true)!,
            lang: _string(method, sub['lang'], '$sp.lang', required: true)!,
          ));
        }
      }
      streams.add(VideoStream(
        url: url,
        type: type! as String,
        quality: _string(method, s['quality'], '$path.quality'),
        headers: _headers(method, s['headers'], '$path.headers'),
        subtitles: subtitles,
      ));
    }
    return VideoPayload(
      streams: streams,
      durationSec: _optionalInt(method, data['durationSec'], 'chapter.durationSec'),
      poster: _string(method, data['poster'], 'chapter.poster'),
      raw: _rawMap(data),
    );
  }

  // --- Work / Chapter -----------------------------------------------------

  static Work _work(
    String method,
    Object? raw,
    Set<MediaKind> declaredKinds, {
    required String path,
  }) {
    if (raw is! Map) {
      throw _fail(method, path, 'expected object, got ${_typeName(raw)}');
    }
    final String id = _string(method, raw['id'], '$path.id', required: true)!;
    if (id.trim().isEmpty) {
      throw _fail(method, '$path.id', 'expected non-empty string');
    }
    final String title = _string(method, raw['title'], '$path.title', required: true, maxChars: kMaxTitleChars)!;

    final Object? tagsRaw = raw['tags'];
    if (tagsRaw is! List) {
      throw _fail(method, '$path.tags', 'expected string array (may be empty), got ${_typeName(tagsRaw)}');
    }
    if (tagsRaw.length > kMaxTags) {
      throw ParkError(
        ErrorCode.limit,
        '$path.tags: expected ≤$kMaxTags tags, got ${tagsRaw.length}',
        method: method,
      );
    }
    final List<String> tags = <String>[];
    for (int i = 0; i < tagsRaw.length; i++) {
      final Object? t = tagsRaw[i];
      if (t is! String) {
        throw _fail(method, '$path.tags[$i]', 'expected string, got ${_typeName(t)}');
      }
      tags.add(t);
    }

    final MediaKind? kind = raw['mediaKind'] is String ? MediaKind.byWire(raw['mediaKind'] as String) : null;
    if (kind == null) {
      throw _fail(method, '$path.mediaKind', 'expected "comic"|"novel"|"video", got ${_show(raw['mediaKind'])}');
    }
    if (!declaredKinds.contains(kind)) {
      throw _fail(
        method,
        '$path.mediaKind',
        'declared mediaKind is [${declaredKinds.map((MediaKind k) => k.wire).join(', ')}], got "${kind.wire}"',
      );
    }

    final Object? extraRaw = raw['extra'];
    if (extraRaw != null && extraRaw is! Map) {
      throw _fail(method, '$path.extra', 'expected object or null, got ${_typeName(extraRaw)}');
    }

    return Work(
      id: id,
      title: title,
      cover: _string(method, raw['cover'], '$path.cover'),
      author: _string(method, raw['author'], '$path.author'),
      summary: _string(method, raw['summary'], '$path.summary', maxChars: kMaxSummaryChars),
      latest: _string(method, raw['latest'], '$path.latest'),
      tags: tags,
      mediaKind: kind,
      extra: extraRaw == null ? null : _rawMap(extraRaw as Map<Object?, Object?>),
      raw: _rawMap(raw),
    );
  }

  static Chapter _chapterItem(String method, Object? raw, {required String path}) {
    if (raw is! Map) {
      throw _fail(method, path, 'expected object, got ${_typeName(raw)}');
    }
    final String id = _string(method, raw['id'], '$path.id', required: true)!;
    final String title = _string(method, raw['title'], '$path.title', required: true)!;
    final Object? indexRaw = raw['index'];
    if (indexRaw is! int) {
      throw _fail(method, '$path.index', 'expected int starting at 1, got ${_typeName(indexRaw)}');
    }
    if (indexRaw < 1) {
      throw _fail(method, '$path.index', 'expected int ≥1, got $indexRaw');
    }
    final int? count = _optionalInt(method, raw['count'], '$path.count');
    if (count != null && count < 0) {
      throw _fail(method, '$path.count', 'expected non-negative int, got $count');
    }
    return Chapter(
      id: id,
      title: title,
      index: indexRaw,
      group: _string(method, raw['group'], '$path.group'),
      count: count,
      raw: _rawMap(raw),
    );
  }

  // --- 基础校验 -----------------------------------------------------------

  static String? _string(
    String method,
    Object? value,
    String path, {
    bool required = false,
    int? maxChars,
  }) {
    if (value == null) {
      if (required) throw _fail(method, path, 'expected string, got null');
      return null;
    }
    if (value is! String) {
      throw _fail(method, path, 'expected string, got ${_typeName(value)}');
    }
    if (maxChars != null && value.runes.length > maxChars) {
      throw _fail(
        method,
        path,
        'expected string ≤$maxChars chars, got ${value.runes.length} chars',
      );
    }
    return value;
  }

  static int? _optionalInt(String method, Object? value, String path) {
    if (value == null) return null;
    if (value is! int) {
      throw _fail(method, path, 'expected int, got ${_typeName(value)}');
    }
    return value;
  }

  static Map<String, Object?>? _headers(String method, Object? value, String path) {
    if (value == null) return null;
    if (value is! Map) {
      throw _fail(method, path, 'expected object of string values, got ${_typeName(value)}');
    }
    final Map<String, Object?> out = <String, Object?>{};
    for (final MapEntry<Object?, Object?> e in value.entries) {
      if (e.value is! String) {
        throw _fail(
          method,
          '$path[${e.key}]',
          'expected string header value, got ${_typeName(e.value)}',
        );
      }
      out['${e.key}'] = e.value;
    }
    return out;
  }

  static Map<String, Object?> _rawMap(Map<Object?, Object?> map) =>
      map.map((Object? k, Object? v) => MapEntry<String, Object?>('$k', v));

  static ParkError _fail(String method, String path, String detail) =>
      ParkError(ErrorCode.parse, '$path: $detail', method: method);

  static String _typeName(Object? v) => switch (v) {
        null => 'null',
        String() => 'string',
        int() => 'int($v)',
        double() => 'double($v)',
        bool() => 'bool($v)',
        List() => 'array(${v.length})',
        Map() => 'object',
        _ => v.runtimeType.toString(),
      };

  static String _show(Object? v) {
    if (v == null) return 'null';
    if (v is String) return '"$v"';
    if (v is List) return 'array(${v.length})';
    if (v is Map) return 'object(${v.length})';
    return '$v';
  }

  static String _kb(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
      : '${(bytes / 1024).toStringAsFixed(1)} KB';
}
