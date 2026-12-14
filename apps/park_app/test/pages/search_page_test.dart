import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/data/fake/fake_search_repository.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/search_result.dart';
import 'package:park_app/ui/pages/search_page.dart';
import 'package:park_app/ui/widgets/search_group_section.dart';

Future<void> pumpSearchPage(WidgetTester tester, SearchPage page) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      themeMode: ThemeMode.dark,
      theme: buildParkTheme(
        accent: AccentId.indigo,
        brightness: Brightness.dark,
      ),
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> submitQuery(WidgetTester tester, String query) async {
  await tester.enterText(find.byType(TextField), query);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('搜索页：搜索历史渲染与清空', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(
      tester,
      SearchPage(
        repository: repo,
        initialHistory: const <String>['雾港', '深空'],
      ),
    );

    expect(find.text(SearchCopy.historyTitle), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '雾港'), findsOneWidget);

    await tester.tap(find.text(SearchCopy.historyClear));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ActionChip, '雾港'), findsNothing);
    expect(find.text(SearchCopy.historyEmpty), findsOneWidget);
  });

  testWidgets('搜索页：提交后才查询，结果按源分组', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(tester, SearchPage(repository: repo));
    expect(repo.searchCount, 0, reason: '输入过程中不该查询');

    await submitQuery(tester, '雾');

    expect(repo.searchCount, 1);
    expect(repo.lastQuery, '雾');
    expect(find.byType(SearchGroupSection), findsWidgets);
    // 「雾」同时命中漫画与小说两个源，所以出现两个分组标题。
    expect(find.text('雾港文库'), findsOneWidget);
    expect(find.text('漫游漫画'), findsOneWidget);
    expect(find.textContaining('雾港夜行'), findsWidgets);
    expect(find.textContaining('雾中来信'), findsWidgets);
  });

  testWidgets('搜索页：媒体筛选会重新检索并带上条件', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '');
    final int afterFirst = repo.searchCount;

    await tester.tap(find.widgetWithText(ChoiceChip, '小说'));
    await tester.pumpAndSettle();

    expect(repo.searchCount, afterFirst + 1);
    expect(repo.lastFilters?.mediaKind?.wire, 'novel');
  });

  testWidgets('搜索页：合并视图与按源分组可切换', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '');

    expect(find.text('漫游漫画'), findsWidgets);

    await tester.tap(find.byTooltip(SearchCopy.merged));
    await tester.pumpAndSettle();

    // 合并视图不再有分组标题，但仍能看到结果条目。
    expect(find.text('漫游漫画'), findsNothing);
    expect(find.textContaining('深空拾荒者'), findsWidgets);
    expect(repo.searchCount, 1);
  });

  testWidgets('搜索页：单源失败只影响该组，重试后恢复', (WidgetTester tester) async {
    final FakeSearchRepository repo =
        FakeSearchRepository(failingSources: const <String>{'src-demo-novel'});

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '');

    expect(find.text(SearchCopy.sourceFailed), findsOneWidget);
    expect(find.text('雾港文库'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, SearchCopy.sourceRetry));
    await tester.pumpAndSettle();

    expect(find.text(SearchCopy.sourceFailed), findsNothing);
    expect(find.textContaining('雾港夜行'), findsWidgets);
  });

  testWidgets('搜索页：分页「加载更多」带上游标', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '');

    expect(find.text(SearchCopy.loadMore), findsOneWidget);
    final int firstPageCount = repo.searchCount;

    await tester.tap(find.text(SearchCopy.loadMore));
    await tester.pumpAndSettle();

    expect(repo.searchCount, firstPageCount + 1);
    expect(repo.lastCursor, isNotNull);
    expect(repo.lastCursor, isNot('0'));
  });

  testWidgets('搜索页：仍在搜索的源数量可见', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository(pendingSources: 2);

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '');

    expect(find.text(formatPendingSources(2)), findsOneWidget);
  });

  testWidgets('搜索页：空态「换个关键词」', (WidgetTester tester) async {
    final FakeSearchRepository repo = FakeSearchRepository();

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '一定搜不到的词');

    expect(find.text(SearchCopy.empty), findsOneWidget);
    expect(find.text(SearchCopy.emptyAction), findsOneWidget);

    await tester.tap(find.text(SearchCopy.emptyAction));
    await tester.pumpAndSettle();
    // 回到未搜索状态：历史区又出现了。
    expect(find.text(SearchCopy.historyTitle), findsOneWidget);
  });

  testWidgets('搜索页：整页失败给人话 + 重试', (WidgetTester tester) async {
    final FakeSearchRepository repo =
        FakeSearchRepository(failure: StateError('E_NETWORK simulated'));

    await pumpSearchPage(tester, SearchPage(repository: repo));
    await submitQuery(tester, '雾');

    expect(find.text(SearchCopy.failure), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);

    repo.failure = null;
    await tester.tap(find.text(SearchCopy.retry));
    await tester.pumpAndSettle();

    expect(find.text(SearchCopy.failure), findsNothing);
    expect(find.byType(SearchGroupSection), findsWidgets);
  });
}
