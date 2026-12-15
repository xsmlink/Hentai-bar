import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/providers.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/data/fake/fake_subscriptions_repository.dart';

import '../support/harness.dart';

/// 详情页的两个真实动作：收藏（落库 → 书架可见）、订阅（→ 书架订阅页可见）。
void main() {
  testWidgets('详情页点收藏 → 书架收藏里出现该作品', (WidgetTester tester) async {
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

    // 发现 → 打开一部**未收藏**的漫画（纸片小镇只在最近阅读里）
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('发现')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纸片小镇').first);
    await tester.pumpAndSettle();
    expect(find.text('详情'), findsOneWidget);

    await tester.tap(find.byTooltip('收藏'));
    await tester.pumpAndSettle();

    // 回书架看收藏
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('收藏')));
    await tester.pumpAndSettle();
    expect(find.text('纸片小镇'), findsWidgets);
  });

  testWidgets('详情页点订阅 → 书架订阅页出现该作品', (WidgetTester tester) async {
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

    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('发现')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('纸片小镇').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('订阅追更'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('收藏')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, '更新'));
    await tester.pumpAndSettle();
    expect(find.text('纸片小镇'), findsWidgets);
  });
}
