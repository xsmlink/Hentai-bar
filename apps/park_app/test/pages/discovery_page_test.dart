import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/data/fake/fake_discovery_repository.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/discovery_feed.dart';
import 'package:park_app/domain/repositories/discovery_repository.dart';
import 'package:park_app/ui/pages/discovery_page.dart';
import 'package:park_app/ui/widgets/discover_category_chips.dart';
import 'package:park_app/ui/widgets/discover_continue_row.dart';
import 'package:park_app/ui/widgets/discover_ranking_list.dart';
import 'package:park_app/ui/widgets/discover_search_bar.dart';
import 'package:park_app/ui/widgets/discover_skeleton.dart';
import 'package:park_app/ui/widgets/discover_update_grid.dart';

/// 首次调用失败、之后成功的仓库（重试用）。
class _FlakyDiscoveryRepository implements DiscoveryRepository {
  _FlakyDiscoveryRepository(this.payload);

  final DiscoveryFeed payload;
  int calls = 0;

  @override
  Future<DiscoveryFeed> feed() async {
    calls += 1;
    if (calls == 1) throw StateError('E_INTERNAL simulated');
    return payload;
  }
}

Future<void> pumpDiscoveryPage(
  WidgetTester tester,
  DiscoveryPage page,
) async {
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
}

void main() {
  testWidgets('发现页：首屏渲染继续看 / 最新更新 / 榜单', (WidgetTester tester) async {
    final FakeDiscoveryRepository repo = FakeDiscoveryRepository();

    await pumpDiscoveryPage(
      tester,
      DiscoveryPage(repository: repo),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DiscoverSearchBar), findsOneWidget);
    expect(find.text(DiscoveryCopy.continueSection), findsOneWidget);
    expect(find.text(DiscoveryCopy.latestSection), findsWidgets);

    final DiscoverContinueRow row =
        tester.widget<DiscoverContinueRow>(find.byType(DiscoverContinueRow));
    expect(row.items.length, greaterThanOrEqualTo(3));
    expect(row.items.where((DiscoveryItem i) => i.progress > 0).length,
        greaterThanOrEqualTo(3));

    final DiscoverUpdateGrid grid =
        tester.widget<DiscoverUpdateGrid>(find.byType(DiscoverUpdateGrid));
    expect(grid.items.length, greaterThanOrEqualTo(18));
    expect(repo.loadCount, 1);

    // 榜单在网格下面，滚到底再断言。
    await tester.drag(find.byType(ListView).first, const Offset(0, -9000));
    await tester.pumpAndSettle();
    expect(find.text(DiscoveryCopy.rankingSection), findsOneWidget);
    final DiscoverRankingList ranking =
        tester.widget<DiscoverRankingList>(find.byType(DiscoverRankingList));
    expect(ranking.items.length, greaterThanOrEqualTo(10));
    expect(ranking.items.first.rank, 1);
  });

  testWidgets('发现页：切换分类只过滤内容区，不重新请求', (WidgetTester tester) async {
    final FakeDiscoveryRepository repo = FakeDiscoveryRepository();

    await pumpDiscoveryPage(tester, DiscoveryPage(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, DiscoveryCategory.comic.label));
    await tester.pumpAndSettle();

    final DiscoverUpdateGrid grid =
        tester.widget<DiscoverUpdateGrid>(find.byType(DiscoverUpdateGrid));
    expect(grid.items.length, greaterThanOrEqualTo(6));
    expect(
      grid.items.every((DiscoveryItem item) => item.mediaKind.wire == 'comic'),
      isTrue,
    );
    // 分类切换不触发仓库调用（内容区只做内存过滤）。
    expect(repo.loadCount, 1);
    // 继续看仍在（只换内容区）。
    expect(find.byType(DiscoverContinueRow), findsOneWidget);
  });

  testWidgets('发现页：下拉刷新会重新拉数据', (WidgetTester tester) async {
    final FakeDiscoveryRepository repo = FakeDiscoveryRepository();

    await pumpDiscoveryPage(tester, DiscoveryPage(repository: repo));
    await tester.pumpAndSettle();
    expect(repo.loadCount, 1);

    await tester.fling(
      find.byType(ListView).first,
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(repo.loadCount, 2);
  });

  testWidgets('发现页：失败显示人话 + 重试，不泄漏错误码', (WidgetTester tester) async {
    final _FlakyDiscoveryRepository repo =
        _FlakyDiscoveryRepository(DiscoverySeed.feed());

    await pumpDiscoveryPage(tester, DiscoveryPage(repository: repo));
    await tester.pumpAndSettle();

    expect(find.text(DiscoveryCopy.failure), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
    expect(find.textContaining('E_INTERNAL'), findsNothing);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
    expect(find.text(DiscoveryCopy.failure), findsNothing);
    expect(find.byType(DiscoverUpdateGrid), findsOneWidget);
  });

  testWidgets('发现页：空态一句话 + 动作', (WidgetTester tester) async {
    final FakeDiscoveryRepository repo =
        FakeDiscoveryRepository(feed: const DiscoveryFeed.empty());

    await pumpDiscoveryPage(tester, DiscoveryPage(repository: repo));
    await tester.pumpAndSettle();

    expect(find.text(DiscoveryCopy.empty), findsOneWidget);
    expect(find.text(DiscoveryCopy.emptyAction), findsOneWidget);

    await tester.tap(find.text(DiscoveryCopy.emptyAction));
    await tester.pumpAndSettle();
    expect(repo.loadCount, 2);
  });

  testWidgets('发现页：超过 400 ms 才显示骨架屏', (WidgetTester tester) async {
    final FakeDiscoveryRepository repo = FakeDiscoveryRepository(
      latency: const Duration(milliseconds: 900),
    );

    await pumpDiscoveryPage(tester, DiscoveryPage(repository: repo));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(DiscoverSkeleton), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DiscoverSkeleton), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(DiscoverSkeleton), findsNothing);
  });

  testWidgets('发现页：搜索入口与「更多」回调', (WidgetTester tester) async {
    int searchTaps = 0;
    final List<String> categories = <String>[];

    await pumpDiscoveryPage(
      tester,
      DiscoveryPage(
        repository: FakeDiscoveryRepository(),
        onOpenSearch: () => searchTaps += 1,
        onOpenCategory: categories.add,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DiscoverSearchBar));
    await tester.pumpAndSettle();
    expect(searchTaps, 1);

    await tester.tap(find.text('更多').first);
    await tester.pumpAndSettle();
    expect(categories, <String>[DiscoveryCategory.all.name]);

    expect(find.byType(DiscoverCategoryChips), findsOneWidget);
  });
}
