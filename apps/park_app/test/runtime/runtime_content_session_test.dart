import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/data/fake/fake_source_engine.dart';
import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/runtime/runtime_content_session.dart';

Map<String, Object?> workJson({String id = 'comic-1'}) => <String, Object?>{
      'id': id,
      'title': '测试作品',
      'tags': <String>['标签'],
      'mediaKind': 'comic',
    };

const Set<MediaKind> comicKinds = <MediaKind>{MediaKind.comic};

RuntimeContentSession sessionWith(FakeSourceEngine engine) => RuntimeContentSession(
      engine: engine,
      sourceId: 'com.test.source',
      sourceCode: 'class Test extends ComicSource {}',
      mediaKinds: comicKinds,
    );

void main() {
  group('RuntimeContentSession：真实源的宿主侧', () {
    test('loadDetail 校验形状并缓存（同一作品只调一次引擎）', () async {
      final FakeSourceEngine engine = FakeSourceEngine(
        detail: <String, Object?>{
          'work': workJson(),
          'chapters': <Object?>[
            <String, Object?>{'id': 'comic-1/c1', 'title': '第 1 话', 'index': 1},
            <String, Object?>{'id': 'comic-1/c2', 'title': '第 2 话', 'index': 2},
          ],
        },
      );
      final RuntimeContentSession session = sessionWith(engine);

      final WorkDetail a = await session.loadDetail('com.test.source', 'comic-1');
      expect(a.work.title, '测试作品');
      expect(a.chapters.length, 2);
      final WorkDetail b = await session.loadDetail('com.test.source', 'comic-1');
      expect(identical(a, b), isTrue);
      expect(engine.calls.where((String c) => c.startsWith('detail:')).length, 1);
      expect(engine.loaded, isTrue);
    });

    test('loadChapter 用 detail 缓存补章节标题（Venera 的 <comic>/<ep> 复合 id）', () async {
      final FakeSourceEngine engine = FakeSourceEngine(
        detail: <String, Object?>{
          'work': workJson(),
          'chapters': <Object?>[
            <String, Object?>{'id': 'comic-1/c1', 'title': '第 1 话', 'index': 1},
          ],
        },
        chapter: <String, Object?>{
          'kind': 'comic',
          'pages': <Object?>[
            <String, Object?>{'url': 'https://example.invalid/p1.jpg'},
          ],
        },
      );
      final RuntimeContentSession session = sessionWith(engine);

      final ChapterContent content =
          await session.loadChapter('com.test.source', 'comic-1/c1');
      expect(content.chapter.title, '第 1 话');
      expect(content.chapter.index, 1);
      expect(content.payload, isA<ComicPayload>());
      expect((content.payload as ComicPayload).pages.single.url, contains('p1.jpg'));
    });

    test('形状不合法 → E_PARSE（不是静默放行）', () async {
      final FakeSourceEngine engine = FakeSourceEngine(
        detail: <String, Object?>{
          'work': <String, Object?>{'id': 'x', 'mediaKind': 'comic'}, // 缺 title / tags
          'chapters': <Object?>[],
        },
      );
      final RuntimeContentSession session = sessionWith(engine);
      await expectLater(
        session.loadDetail('com.test.source', 'x'),
        throwsA(isA<ParkError>().having((ParkError e) => e.code, 'code', ErrorCode.parse)),
      );
    });

    test('源抛的协议错误原样上抛（E_NOTFOUND 不变成 E_INTERNAL）', () async {
      final FakeSourceEngine engine = FakeSourceEngine(
        failure: ParkError(ErrorCode.notfound, '作品不存在'),
      );
      final RuntimeContentSession session = sessionWith(engine);
      await expectLater(
        session.loadDetail('com.test.source', 'nope'),
        throwsA(isA<ParkError>().having((ParkError e) => e.code, 'code', ErrorCode.notfound)),
      );
    });

    test('媒体类型不匹配 → E_PARSE（源声明 comic，却返回 novel 作品）', () async {
      final FakeSourceEngine engine = FakeSourceEngine(
        detail: <String, Object?>{
          'work': <String, Object?>{
            'id': 'n1',
            'title': '小说',
            'tags': <String>[],
            'mediaKind': 'novel',
          },
          'chapters': <Object?>[],
        },
      );
      final RuntimeContentSession session = sessionWith(engine);
      await expectLater(
        session.loadDetail('com.test.source', 'n1'),
        throwsA(isA<ParkError>().having((ParkError e) => e.code, 'code', ErrorCode.parse)),
      );
    });

    test('load 失败（脚本不是 ComicSource）时调用直接失败，不会去调引擎', () async {
      final FakeSourceEngine engine = _BrokenEngine();
      final RuntimeContentSession session = RuntimeContentSession(
        engine: engine,
        sourceId: 'com.test.source',
        sourceCode: 'not a source',
        mediaKinds: comicKinds,
      );
      await expectLater(
        session.loadDetail('com.test.source', 'x'),
        throwsA(isA<ParkError>().having((ParkError e) => e.code, 'code', ErrorCode.parse)),
      );
      expect(engine.calls, isEmpty);
    });

    test('dispose 透传到引擎', () async {
      final FakeSourceEngine engine = FakeSourceEngine();
      await sessionWith(engine).dispose();
      expect(engine.disposed, isTrue);
    });
  });
}

class _BrokenEngine extends FakeSourceEngine {
  @override
  Future<void> load({
    required String sourceId,
    required String sourceCode,
    Map<String, Object?> store = const <String, Object?>{},
  }) async {
    throw ParkError(ErrorCode.parse, '源脚本里没有 "class X extends ComicSource"');
  }
}
