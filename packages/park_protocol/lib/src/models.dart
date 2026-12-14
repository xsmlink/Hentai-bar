/// 协议数据形状（`SPEC.md` 4.2.1 / 4.3 / 附录 B）。
library;

import 'manifest.dart' show MediaKind;

/// 章节载荷与结果对象的共同基类：全部只读，且保留原始 JSON 便于透传未知字段。
sealed class ParkJson {
  const ParkJson(this.raw);

  /// 原始 JSON（只读视图）。宿主对未知字段一律忽略并原样透传（`SPEC.md` 4.5）。
  final Map<String, Object?> raw;
}

/// 列表条目。
class Work extends ParkJson {
  const Work({
    required this.id,
    required this.title,
    required this.tags,
    required this.mediaKind,
    this.cover,
    this.author,
    this.summary,
    this.latest,
    this.extra,
    Map<String, Object?>? raw,
  }) : super(raw ?? const <String, Object?>{});

  final String id;
  final String title;

  /// 绝对 URL 或本包 `assets/` 相对路径。
  final String? cover;
  final String? author;

  /// 标签，≤ 20 条。
  final List<String> tags;
  final String? summary;

  /// 最新章节展示用。
  final String? latest;
  final MediaKind mediaKind;

  /// 源自定义，壳原样存、原样回传。
  final Map<String, Object?>? extra;

  @override
  String toString() => 'Work($id, $title, ${mediaKind.wire})';
}

/// 章节条目。
class Chapter extends ParkJson {
  const Chapter({
    required this.id,
    required this.title,
    required this.index,
    this.group,
    this.count,
    Map<String, Object?>? raw,
  }) : super(raw ?? const <String, Object?>{});

  final String id;
  final String title;

  /// 从 1 开始，用于跨源对齐进度。
  final int index;

  /// 卷 / 季。
  final String? group;

  /// 页数或时长（秒），可空。
  final int? count;

  @override
  String toString() => 'Chapter($id, #$index, $title)';
}

/// `feed` / `search` 的返回。
class FeedPage extends ParkJson {
  const FeedPage({required this.items, this.next, Map<String, Object?>? raw})
      : super(raw ?? const <String, Object?>{});

  final List<Work> items;

  /// 不透明游标，宿主原样回传，不得解析。
  final String? next;
}

/// `detail` 的返回。
class DetailResult extends ParkJson {
  const DetailResult({
    required this.work,
    required this.chapters,
    Map<String, Object?>? raw,
  }) : super(raw ?? const <String, Object?>{});

  final Work work;
  final List<Chapter> chapters;
}

/// 漫画单页。
class ComicPage {
  const ComicPage({required this.url, this.headers, this.width, this.height});

  final String url;
  final Map<String, Object?>? headers;
  final int? width;
  final int? height;

  Map<String, Object?> toJson() => <String, Object?>{
        'url': url,
        if (headers != null) 'headers': headers,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      };
}

/// 视频字幕轨。
class Subtitle {
  const Subtitle({required this.url, required this.lang});

  final String url;
  final String lang;

  Map<String, Object?> toJson() => <String, Object?>{'url': url, 'lang': lang};
}

/// 视频流。
class VideoStream {
  const VideoStream({
    required this.url,
    required this.type,
    this.quality,
    this.headers,
    this.subtitles = const <Subtitle>[],
  });

  final String url;

  /// `hls` / `dash` / `mp4`。
  final String type;
  final String? quality;
  final Map<String, Object?>? headers;
  final List<Subtitle> subtitles;

  Map<String, Object?> toJson() => <String, Object?>{
        'url': url,
        'type': type,
        if (quality != null) 'quality': quality,
        if (headers != null) 'headers': headers,
        if (subtitles.isNotEmpty)
          'subtitles': subtitles.map((Subtitle s) => s.toJson()).toList(),
      };
}

/// `chapter` 的三种载荷之一。
sealed class ChapterPayload extends ParkJson {
  const ChapterPayload(super.raw);

  /// 载荷类型，等于 `kind` 字段。
  MediaKind get kind;
}

/// 漫画章节载荷。
class ComicPayload extends ChapterPayload {
  const ComicPayload({required this.pages, Map<String, Object?>? raw})
      : super(raw ?? const <String, Object?>{});

  final List<ComicPage> pages;

  @override
  MediaKind get kind => MediaKind.comic;
}

/// 小说章节载荷。
class NovelPayload extends ChapterPayload {
  const NovelPayload({
    required this.format,
    required this.content,
    this.title,
    Map<String, Object?>? raw,
  }) : super(raw ?? const <String, Object?>{});

  /// `text` 或 `html`。
  final String format;
  final String content;
  final String? title;

  @override
  MediaKind get kind => MediaKind.novel;
}

/// 视频章节载荷。
class VideoPayload extends ChapterPayload {
  const VideoPayload({
    required this.streams,
    this.durationSec,
    this.poster,
    Map<String, Object?>? raw,
  }) : super(raw ?? const <String, Object?>{});

  final List<VideoStream> streams;
  final int? durationSec;
  final String? poster;

  @override
  MediaKind get kind => MediaKind.video;
}

/// `Schema.validate` 的结果：三个方法各自非空，其余为 `null`。
sealed class Validated {
  const Validated(this.method);

  /// 被校验的方法名（`feed` / `search` / `detail` / `chapter`）。
  final String method;

  FeedPage? get feed => null;
  DetailResult? get detail => null;
  ChapterPayload? get chapter => null;
}

class FeedValidated extends Validated {
  const FeedValidated(super.method, this.page);

  final FeedPage page;

  @override
  FeedPage get feed => page;
}

class DetailValidated extends Validated {
  const DetailValidated(super.method, this.result);

  final DetailResult result;

  @override
  DetailResult get detail => result;
}

class ChapterValidated extends Validated {
  const ChapterValidated(super.method, this.payload);

  final ChapterPayload payload;

  @override
  ChapterPayload get chapter => payload;
}
