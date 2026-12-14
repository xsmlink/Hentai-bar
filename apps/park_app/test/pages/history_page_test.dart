import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/failure_copy.dart';
import 'package:park_app/ui/pages/history_page.dart';

import '../support/harness.dart';

void main() {
  testWidgets('历史：按时间倒序渲染', (WidgetTester tester) async {
    await pumpParkPage(tester, const HistoryPage());
    await tester.pumpAndSettle();

    expect(find.text('深空拾荒者'), findsOneWidget);
    expect(find.text('第 12 话 静默区'), findsOneWidget);
    expect(find.text('纸片小镇'), findsOneWidget);

    // 最近一条在最上面。
    final Offset first = tester.getTopLeft(find.text('第 12 话 静默区'));
    final Offset third = tester.getTopLeft(find.text('第 7 话 屋顶'));
    expect(first.dy, lessThan(third.dy));
  });

  testWidgets('历史：空态', (WidgetTester tester) async {
    await pumpParkPage(
      tester,
      const HistoryPage(),
      overrides: fastOverrides(
        progress: FakeProgressRepository(
          entries: const [],
          latency: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(FailureCopy.emptyHistory), findsOneWidget);
    expect(find.text('清空'), findsNothing);
  });

  testWidgets('历史：清空需要二次确认', (WidgetTester tester) async {
    await pumpParkPage(tester, const HistoryPage());
    await tester.pumpAndSettle();

    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();

    expect(find.text('清空阅读历史？'), findsOneWidget);

    // 取消：记录还在。
    await tester.tap(find.widgetWithText(TextButton, '取消'));
    await tester.pumpAndSettle();
    expect(find.text('第 12 话 静默区'), findsOneWidget);

    // 再来一次并确认：清空成功。
    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '清空'));
    await tester.pumpAndSettle();

    expect(find.text(FailureCopy.emptyHistory), findsOneWidget);
    expect(find.text('第 12 话 静默区'), findsNothing);
  });
}
