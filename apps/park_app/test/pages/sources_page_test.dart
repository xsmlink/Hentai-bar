import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/domain/models/catalog_source.dart';
import 'package:park_app/domain/repositories/catalog_repository.dart';
import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/runtime/source_diagnostics.dart';
import 'package:park_app/runtime/source_probe.dart';
import 'package:park_app/ui/pages/sources_page.dart';

import '../support/harness.dart';

class _Catalog implements CatalogRepository {
  _Catalog(this.sources);
  final List<CatalogSource> sources;
  final List<String> calls = <String>[];

  @override
  Future<List<CatalogSource>> all() async => sources;
  @override
  Future<void> install(String key) async => calls.add('install:$key');
  @override
  Future<void> uninstall(String key) async => calls.add('uninstall:$key');
  @override
  Future<String?> scriptOf(String key) async => null;
  @override
  Future<void> setEnabled(String key, {required bool enabled}) async {}
}

CatalogSource _src(String key, {bool installed = false}) => CatalogSource(
      key: key,
      name: '源 $key',
      scriptUrl: 'https://example.invalid/$key.js',
      version: '1.0.0',
      installed: installed,
    );

void main() {
  testWidgets('目录：未安装显示「安装」，已安装显示「卸载」', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      SourcesPage(repository: _Catalog(<CatalogSource>[_src('a'), _src('b', installed: true)])),
    );
    await tester.pumpAndSettle();
    expect(find.text('安装'), findsOneWidget);
    expect(find.text('卸载'), findsOneWidget);
  });

  testWidgets('点安装会调用仓库', (WidgetTester tester) async {
    useTallSurface(tester);
    final _Catalog repo = _Catalog(<CatalogSource>[_src('a')]);
    await pumpParkPage(tester, SourcesPage(repository: repo));
    await tester.pumpAndSettle();
    await tester.tap(find.text('安装'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('install:a'));
  });

  testWidgets('已安装源显示运行时诊断：状态、访问过的域、最近错误', (WidgetTester tester) async {
    useTallSurface(tester);
    final SourceDiagnostics diag = SourceDiagnostics()
      ..host('a', 'nas.example.lan')
      ..log('a', '源已装载')
      ..error('a', ParkError(ErrorCode.timeout, '请求超时'));
    await pumpParkPage(
      tester,
      SourcesPage(
        repository: _Catalog(<CatalogSource>[_src('a', installed: true)]),
        diagnostics: diag,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('最近失败'), findsOneWidget);
    expect(find.textContaining('nas.example.lan'), findsOneWidget);
    expect(find.textContaining('E_TIMEOUT'), findsOneWidget);
    expect(find.textContaining('日志（'), findsOneWidget);
  });

  testWidgets('卸载要二次确认：取消不调用仓库，确认才卸载', (WidgetTester tester) async {
    useTallSurface(tester);
    final _Catalog repo = _Catalog(<CatalogSource>[_src('a', installed: true)]);
    await pumpParkPage(tester, SourcesPage(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('卸载'));
    await tester.pumpAndSettle();
    expect(find.textContaining('卸载「源 a」'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);

    await tester.tap(find.text('卸载'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '卸载'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('uninstall:a'));
  });

  testWidgets('自检：点一下给出通过结论', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      SourcesPage(
        repository: _Catalog(<CatalogSource>[_src('a', installed: true)]),
        probe: SourceProbe(_OkSession()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('source-probe-a')));
    await tester.pumpAndSettle();

    expect(find.textContaining('自检通过'), findsOneWidget);
  });
}

class _OkSession implements ContentSession {
  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async => <Work>[
        const Work(id: 'w1', title: '作品', tags: <String>[], mediaKind: MediaKind.comic),
      ];

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async => WorkDetail(
        sourceId: sourceId,
        work: const Work(id: 'w1', title: '作品', tags: <String>[], mediaKind: MediaKind.comic),
        chapters: <Chapter>[const Chapter(id: 'c1', title: '第 1 话', index: 1)],
      );

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async =>
      throw UnimplementedError();

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async =>
      const <Work>[];
}
