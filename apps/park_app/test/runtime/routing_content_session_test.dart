import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/data/fake/demo_content_session.dart';
import 'package:park_app/data/fake/fake_source_engine.dart';
import 'package:park_app/domain/models/catalog_source.dart';
import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/domain/repositories/catalog_repository.dart';
import 'package:park_app/runtime/routing_content_session.dart';

/// 假源目录：只提供脚本正文，其余方法空实现。
class _Catalog implements CatalogRepository {
  _Catalog({this.scripts = const <String, String>{}});

  final Map<String, String> scripts;
  final List<String> installed = <String>[];

  @override
  Future<List<CatalogSource>> all() async => <CatalogSource>[
        for (final String key in scripts.keys)
          CatalogSource(
            key: key,
            name: key,
            scriptUrl: 'script://$key',
            version: '1.0.0',
            installed: installed.contains(key),
          ),
      ];

  @override
  Future<void> install(String key) async => installed.add(key);

  @override
  Future<void> uninstall(String key) async => installed.remove(key);

  @override
  Future<String?> scriptOf(String key) async => scripts[key];

  @override
  Future<void> setEnabled(String key, {required bool enabled}) async {}
}

void main() {
  test('演示源走内置库，不碰运行时引擎', () async {
    final FakeSourceEngine engine = FakeSourceEngine();
    final RoutingContentSession session = RoutingContentSession(
      demoSession: DemoContentSession(),
      // 默认不再带演示源：这里显式声明「演示源」才能走内置库
      demoSourceIds: const <String>{'src-demo-comic'},
      catalog: _Catalog(),
      engineFactory: () => engine,
    );

    final WorkDetail detail = await session.loadDetail('src-demo-comic', 'work-deep-space');
    expect(detail.work.title, '深空拾荒者');
    expect(engine.loaded, isFalse, reason: '演示源不该启动引擎');
  });

  test('已安装的真实源：取脚本 → 建运行时会话 → 返回详情', () async {
    final FakeSourceEngine engine = FakeSourceEngine(
      detail: <String, Object?>{
        'work': <String, Object?>{
          'id': 'a1',
          'title': '真实条目',
          'tags': <String>['x'],
          'mediaKind': 'comic',
        },
        'chapters': <Object?>[
          <String, Object?>{'id': 'a1/c1', 'title': '第 1 话', 'index': 1},
        ],
      },
    );
    final RoutingContentSession session = RoutingContentSession(
      demoSession: DemoContentSession(),
      catalog: _Catalog(scripts: <String, String>{'lanraragi': 'class Lanraragi extends ComicSource {}'}),
      engineFactory: () => engine,
    );

    final WorkDetail detail = await session.loadDetail('lanraragi', 'a1');
    expect(detail.work.title, '真实条目');
    expect(detail.chapters.single.title, '第 1 话');
    expect(engine.loaded, isTrue);
    expect(engine.loadedSourceId, 'lanraragi');
    expect(engine.loadedSourceCode, contains('extends ComicSource'));
  });

  test('同一个源第二次调用复用会话（不重复装载引擎）', () async {
    int created = 0;
    final FakeSourceEngine engine = FakeSourceEngine(
      detail: <String, Object?>{
        'work': <String, Object?>{'id': 'a1', 'title': 't', 'tags': <String>[], 'mediaKind': 'comic'},
        'chapters': <Object?>[],
      },
    );
    final RoutingContentSession session = RoutingContentSession(
      demoSession: DemoContentSession(),
      catalog: _Catalog(scripts: <String, String>{'src': 'class S extends ComicSource {}'}),
      engineFactory: () {
        created += 1;
        return engine;
      },
    );

    await session.loadDetail('src', 'a1');
    await session.loadDetail('src', 'a1');
    expect(created, 1);
  });

  test('没安装的源 → E_NOTFOUND 并提示去装源', () async {
    final RoutingContentSession session = RoutingContentSession(
      demoSession: DemoContentSession(),
      catalog: _Catalog(),
      engineFactory: () => FakeSourceEngine(),
    );
    await expectLater(
      session.loadDetail('not-installed', 'x'),
      throwsA(isA<ParkError>()
          .having((ParkError e) => e.code, 'code', ErrorCode.notfound)
          .having((ParkError e) => e.message, 'message', contains('源与插件'))),
    );
  });

  test('dispose 释放所有运行时', () async {
    final FakeSourceEngine engine = FakeSourceEngine(
      detail: <String, Object?>{
        'work': <String, Object?>{'id': 'a1', 'title': 't', 'tags': <String>[], 'mediaKind': 'comic'},
        'chapters': <Object?>[],
      },
    );
    final RoutingContentSession session = RoutingContentSession(
      demoSession: DemoContentSession(),
      catalog: _Catalog(scripts: <String, String>{'src': 'class S extends ComicSource {}'}),
      engineFactory: () => engine,
    );
    await session.loadDetail('src', 'a1');
    await session.dispose();
    expect(engine.disposed, isTrue);
  });
}
