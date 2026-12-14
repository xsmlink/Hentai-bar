import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/failure_copy.dart';
import 'package:park_app/app/routes.dart';
import 'package:park_app/ui/pages/shelf_page.dart';
import 'package:park_app/ui/pages/sources_page.dart';
import 'package:park_app/ui/widgets/skeleton.dart';
import 'package:park_app/ui/widgets/work_tiles.dart';

import '../support/harness.dart';

void main() {
  testWidgets('书架：有数据时渲染收藏网格，可切到最近阅读', (WidgetTester tester) async {
    await pumpParkPage(tester, const ShelfPage());
    await tester.pumpAndSettle();

    expect(find.byType(WorkGridCard), findsWidgets);
    expect(find.text('深空拾荒者'), findsOneWidget);
    expect(find.text('雾港夜行'), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, '最近阅读'));
    await tester.pumpAndSettle();

    expect(find.text('山与海之间'), findsOneWidget);
    expect(find.text('纸片小镇'), findsOneWidget);
  });

  testWidgets('书架：空态显示一句话 + 去装源按钮', (WidgetTester tester) async {
    await pumpParkPage(
      tester,
      const ShelfPage(),
      overrides: fastOverrides(
        library: FakeLibraryRepository(
          entries: const [],
          latency: Duration.zero,
        ),
      ),
      onGenerateRoute: ParkRouter.onGenerateRoute,
    );
    await tester.pumpAndSettle();

    expect(find.text(FailureCopy.emptyShelf), findsOneWidget);
    expect(find.text('去装源'), findsOneWidget);

    await tester.tap(find.text('去装源'));
    await tester.pumpAndSettle();
    // 「去装源」现在真的导航到源与插件页（不再是占位提示）
    expect(find.byType(SourcesPage), findsOneWidget);
  });

  testWidgets('书架：取消收藏后该作品从收藏 Tab 消失', (WidgetTester tester) async {
    await pumpParkPage(tester, const ShelfPage());
    await tester.pumpAndSettle();

    expect(find.text('深空拾荒者'), findsOneWidget);

    await tester.tap(find.byTooltip('取消收藏').first);
    await tester.pumpAndSettle();

    expect(find.text('深空拾荒者'), findsNothing);
    expect(find.text('雾港夜行'), findsOneWidget);
  });

  testWidgets('书架：网格 / 列表切换', (WidgetTester tester) async {
    await pumpParkPage(tester, const ShelfPage());
    await tester.pumpAndSettle();

    expect(find.byType(WorkGridCard), findsWidgets);

    await tester.tap(find.byTooltip('列表视图'));
    await tester.pumpAndSettle();

    expect(find.byType(WorkListRow), findsWidgets);
  });

  testWidgets('书架：加载超过 400 ms 才显示骨架屏', (WidgetTester tester) async {
    await pumpParkPage(
      tester,
      const ShelfPage(),
      overrides: fastOverrides(
        library: FakeLibraryRepository(
          latency: const Duration(milliseconds: 800),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(GridSkeleton), findsNothing);

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(GridSkeleton), findsOneWidget);

    // 让数据到齐，骨架退场（避免测试结束时有挂起的计时器）。
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byType(GridSkeleton), findsNothing);
  });
}
