import 'dart:convert';

import 'package:park_protocol/park_protocol.dart';
import 'package:test/test.dart';

const Set<MediaKind> allKinds = <MediaKind>{MediaKind.comic, MediaKind.novel, MediaKind.video};
const Set<MediaKind> comicOnly = <MediaKind>{MediaKind.comic};

Map<String, Object?> work({
  String id = 'comic-1',
  String title = '示例作品',
  String kind = 'comic',
}) =>
    <String, Object?>{
      'id': id,
      'title': title,
      'tags': <String>['奇幻', '冒险'],
      'mediaKind': kind,
      'cover': 'http://127.0.0.1:8787/img/comic-1/1.png',
      'author': '佚名',
      'summary': '摘要',
      'latest': '第 2 话',
    };

Map<String, Object?> feedBody({List<Object?>? items, Object? next = '2'}) => <String, Object?>{
      'items': items ?? <Object?>[work(), work(id: 'comic-2', title: '第二部')],
      'next': next,
    };

Matcher parkError(ErrorCode code, {String? messageContains}) {
  final TypeMatcher<ParkError> base =
      isA<ParkError>().having((ParkError e) => e.code, 'code', code);
  if (messageContains == null) return base;
  return allOf(
    base,
    isA<ParkError>().having((ParkError e) => e.message, 'message', contains(messageContains)),
  );
}

void main() {
  group('feed / search', () {
    test('合法两页（游标原样透传）', () {
      final Validated v = Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody());
      final FeedPage page = v.feed!;
      expect(page.items.length, 2);
      expect(page.next, '2');
      expect(page.items.first.mediaKind, MediaKind.comic);
      expect(page.items.first.tags, <String>['奇幻', '冒险']);

      final Validated last =
          Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(next: null));
      expect(last.feed!.next, isNull);
    });

    test('items 不是数组', () {
      expect(
        () => Schema.validate(kMethodFeed,
            declaredKinds: allKinds, data: <String, Object?>{'items': 'nope'}),
        throwsA(parkError(ErrorCode.parse, messageContains: 'feed.items: expected array of Work, got string')),
      );
    });

    test('缺 title：错误路径精确到条目字段', () {
      final Map<String, Object?> bad = work()..remove('title');
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(items: <Object?>[bad])),
        throwsA(parkError(ErrorCode.parse, messageContains: 'feed.items[0].title: expected string, got null')),
      );
    });

    test('title 超 200 字', () {
      expect(
        () => Schema.validate(kMethodFeed,
            declaredKinds: allKinds, data: feedBody(items: <Object?>[work(title: 'x' * 201)])),
        throwsA(parkError(ErrorCode.parse, messageContains: 'expected string ≤200 chars, got 201 chars')),
      );
    });

    test('tags 超 20 条算超限而不是形状错', () {
      final Map<String, Object?> bad = work()..['tags'] = List<String>.generate(21, (int i) => 't$i');
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(items: <Object?>[bad])),
        throwsA(parkError(ErrorCode.limit, messageContains: 'expected ≤20 tags')),
      );
    });

    test('tags 缺省不算合法（必填数组）', () {
      final Map<String, Object?> bad = work()..remove('tags');
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(items: <Object?>[bad])),
        throwsA(parkError(ErrorCode.parse)),
      );
    });

    test('mediaKind 与 manifest 声明不符', () {
      expect(
        () => Schema.validate(kMethodFeed,
            declaredKinds: comicOnly, data: feedBody(items: <Object?>[work(kind: 'novel')])),
        throwsA(parkError(ErrorCode.parse, messageContains: 'declared mediaKind is [comic], got "novel"')),
      );
    });

    test('next 不是字符串', () {
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(next: 2)),
        throwsA(parkError(ErrorCode.parse, messageContains: 'feed.next: expected string cursor or null, got int(2)')),
      );
    });

    test('单页超过 500 条算超限', () {
      final List<Object?> many = List<Object?>.generate(501, (int i) => work(id: 'comic-$i'));
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(items: many)),
        throwsA(parkError(ErrorCode.limit)),
      );
    });

    test('未知字段不影响解析且被保留', () {
      final Map<String, Object?> raw = work()..['originUrl'] = 'http://127.0.0.1:8787/x';
      final FeedPage page = Schema
          .validate(kMethodFeed, declaredKinds: allKinds, data: feedBody(items: <Object?>[raw]))
          .feed!;
      expect(page.items.first.raw['originUrl'], 'http://127.0.0.1:8787/x');
    });
  });

  group('detail', () {
    Map<String, Object?> detailBody({
      Object? work0,
      List<Object?>? chapters,
    }) =>
        <String, Object?>{
          'work': work0 ?? work(kind: 'comic'),
          'chapters': chapters ??
              <Object?>[
                <String, Object?>{'id': 'comic-1-c1', 'title': '第 1 话', 'index': 1, 'count': 8},
                <String, Object?>{'id': 'comic-1-c2', 'title': '第 2 话', 'index': 2},
              ],
        };

    test('合法', () {
      final DetailResult r =
          Schema.validate(kMethodDetail, declaredKinds: allKinds, data: detailBody()).detail!;
      expect(r.work.id, 'comic-1');
      expect(r.chapters.map((Chapter c) => c.index), <int>[1, 2]);
      expect(r.chapters.first.count, 8);
    });

    test('章节 index 从 0 开始', () {
      expect(
        () => Schema.validate(kMethodDetail,
            declaredKinds: allKinds,
            data: detailBody(chapters: <Object?>[
              <String, Object?>{'id': 'c', 'title': 't', 'index': 0},
            ])),
        throwsA(parkError(ErrorCode.parse, messageContains: 'expected int ≥1, got 0')),
      );
    });

    test('章节顺序倒挂', () {
      expect(
        () => Schema.validate(kMethodDetail,
            declaredKinds: allKinds,
            data: detailBody(chapters: <Object?>[
              <String, Object?>{'id': 'c2', 'title': 't2', 'index': 2},
              <String, Object?>{'id': 'c1', 'title': 't1', 'index': 1},
            ])),
        throwsA(parkError(ErrorCode.parse, messageContains: 'expected ascending order')),
      );
    });

    test('章节超过 5000 条', () {
      final List<Object?> many = List<Object?>.generate(
        5001,
        (int i) => <String, Object?>{'id': 'c$i', 'title': 't', 'index': i + 1},
      );
      expect(
        () => Schema.validate(kMethodDetail, declaredKinds: allKinds, data: detailBody(chapters: many)),
        throwsA(parkError(ErrorCode.limit, messageContains: 'expected ≤5000 chapters')),
      );
    });
  });

  group('chapter 三种载荷', () {
    test('comic 合法', () {
      final ChapterPayload p = Schema.validate(
        kMethodChapter,
        declaredKinds: allKinds,
        data: <String, Object?>{
          'kind': 'comic',
          'pages': <Object?>[
            <String, Object?>{'url': 'http://127.0.0.1:8787/img/comic-1/1.png', 'width': 800, 'height': 1200},
            <String, Object?>{'url': 'http://127.0.0.1:8787/img/comic-1/2.png'},
          ],
        },
      ).chapter!;
      expect(p, isA<ComicPayload>());
      expect((p as ComicPayload).pages.length, 2);
      expect(p.pages.first.width, 800);
    });

    test('comic pages 为空', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: allKinds,
            data: <String, Object?>{'kind': 'comic', 'pages': <Object?>[]}),
        throwsA(parkError(ErrorCode.parse, messageContains: 'expected at least one page')),
      );
    });

    test('comic 缺 url', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: allKinds,
            data: <String, Object?>{
              'kind': 'comic',
              'pages': <Object?>[<String, Object?>{'width': 1}],
            }),
        throwsA(parkError(ErrorCode.parse, messageContains: 'chapter.pages[0].url: expected string, got null')),
      );
    });

    test('novel 合法 text', () {
      final NovelPayload p = Schema.validate(
        kMethodChapter,
        declaredKinds: allKinds,
        data: <String, Object?>{'kind': 'novel', 'format': 'text', 'content': '正文', 'title': '第 1 章'},
      ).chapter! as NovelPayload;
      expect(p.format, 'text');
      expect(p.content, '正文');
      expect(p.title, '第 1 章');
    });

    test('novel format 非法', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: allKinds,
            data: <String, Object?>{'kind': 'novel', 'format': 'markdown', 'content': 'x'}),
        throwsA(parkError(ErrorCode.parse, messageContains: 'chapter.format: expected "text"|"html"')),
      );
    });

    test('novel 正文超 512 KB 算超限', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: allKinds,
            data: <String, Object?>{
              'kind': 'novel',
              'format': 'text',
              'content': 'x' * (kMaxNovelContentBytes + 1),
            }),
        throwsA(parkError(ErrorCode.limit, messageContains: 'split the chapter')),
      );
    });

    test('video 合法（含字幕）', () {
      final VideoPayload p = Schema.validate(
        kMethodChapter,
        declaredKinds: allKinds,
        data: <String, Object?>{
          'kind': 'video',
          'streams': <Object?>[
            <String, Object?>{
              'url': 'http://127.0.0.1:8787/media/video-1/master.m3u8',
              'type': 'hls',
              'quality': '1080p',
              'subtitles': <Object?>[
                <String, Object?>{'url': 'http://127.0.0.1:8787/sub.vtt', 'lang': 'zh'},
              ],
            },
          ],
          'durationSec': 1440,
          'poster': 'http://127.0.0.1:8787/img/video-1/1.png',
        },
      ).chapter! as VideoPayload;
      expect(p.streams.single.type, 'hls');
      expect(p.streams.single.subtitles.single.lang, 'zh');
      expect(p.durationSec, 1440);
    });

    test('video type 非法', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: allKinds,
            data: <String, Object?>{
              'kind': 'video',
              'streams': <Object?>[<String, Object?>{'url': 'u', 'type': 'flv'}],
            }),
        throwsA(parkError(ErrorCode.parse, messageContains: 'chapter.streams[0].type')),
      );
    });

    test('章节 kind 与声明不一致', () {
      expect(
        () => Schema.validate(kMethodChapter,
            declaredKinds: comicOnly,
            data: <String, Object?>{'kind': 'video', 'streams': <Object?>[]}),
        throwsA(parkError(ErrorCode.parse, messageContains: 'declared mediaKind is [comic], got "video"')),
      );
    });
  });

  group('限额与方法', () {
    test('入参超 64 KB', () {
      expect(
        () => Schema.checkParams(kMethodFeed, <String, Object?>{'blob': 'x' * (kMaxParamsBytes + 1)}),
        throwsA(parkError(ErrorCode.limit, messageContains: 'params too large')),
      );
    });

    test('返回体超 2 MB', () {
      final Map<String, Object?> huge = <String, Object?>{
        'kind': 'novel',
        'format': 'text',
        'content': 'x' * (kMaxResultBytes + 1),
      };
      expect(
        () => Schema.validate(kMethodChapter, declaredKinds: allKinds, data: huge),
        throwsA(parkError(ErrorCode.limit)),
      );
    });

    test('未知方法', () {
      expect(
        () => Schema.validate('delete', declaredKinds: allKinds, data: <String, Object?>{}),
        throwsA(parkError(ErrorCode.unsupported)),
      );
    });

    test('根不是对象', () {
      expect(
        () => Schema.validate(kMethodFeed, declaredKinds: allKinds, data: <Object?>[]),
        throwsA(parkError(ErrorCode.parse, messageContains: '(root): expected object')),
      );
    });

    test('返回体里的不可序列化值', () {
      expect(
        () => Schema.validate(kMethodFeed,
            declaredKinds: allKinds,
            data: <String, Object?>{
              'items': <Object?>[
                <String, Object?>{
                  'id': 'x',
                  'title': 't',
                  'tags': <String>[],
                  'mediaKind': 'comic',
                  'extra': <String, Object?>{'fn': () {}},
                },
              ],
            }),
        throwsA(parkError(ErrorCode.parse, messageContains: 'JSON-serializable')),
      );
    });
  });

  group('往返', () {
    test('jsonEncode 后重新校验一致', () {
      final Map<String, Object?> body = feedBody();
      final Object? decoded = jsonDecode(jsonEncode(body));
      final FeedPage a =
          Schema.validate(kMethodFeed, declaredKinds: allKinds, data: body).feed!;
      final FeedPage b =
          Schema.validate(kMethodFeed, declaredKinds: allKinds, data: decoded).feed!;
      expect(jsonEncode(a.raw), jsonEncode(b.raw));
    });
  });
}
