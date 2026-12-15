import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/providers.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/data/fake/fake_subscriptions_repository.dart';

import '../support/harness.dart';

/// 详情页的三个真实动作：收藏（落库 → 书架可见）、订阅（→ 书架更新页）、下载本章。
void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...fastOverrides(library: FakeLibraryRepository(latency: Duration.zero)),
          subscriptionsRepositoryProvider
              .overrideWithValue(FakeSubscriptionsRepository(latency: Duration.zero)),
        ],
        child: const ParkApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openPaperTown(WidgetTester tester) async {
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('发现')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纸片小镇').first);
    await tester.pumpAndSettle();
  }

  testWidgets('详情页点收藏 → 书架收藏里出现该作品', (WidgetTester tester) async {
    await pumpApp(tester);
    await openPaperTown(tester);

    await tester.tap(find.byTooltip('收藏'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('收藏')));
    await tester.pumpAndSettle();
    expect(find.text('纸片小镇'), findsWidgets);
  });

  testWidgets('详情页点订阅 → 书架「更新」页出现该作品', (WidgetTester tester) async {
    await pumpApp(tester);
    await openPaperTown(tester);

    await tester.tap(find.byTooltip('订阅追更'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('收藏')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, '更新'));
    await tester.pumpAndSettle();
    expect(find.text('纸片小镇'), findsWidgets);
  });

  testWidgets('详情页点「下载本章」→ 提示已加入下载', (WidgetTester tester) async {
    await pumpApp(tester);
    await openPaperTown(tester);

    await tester.tap(find.byTooltip('下载本章'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已加入下载'), findsOneWidget);
  });
}
