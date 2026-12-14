import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/ui/pages/settings_page.dart';

import '../support/harness.dart';

/// 备份与恢复：显示备份位置；恢复必须二次确认。
void main() {
  testWidgets('备份区显示「备份位置」，内存实现给出提示文案', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(
        settings: FakeSettingsRepository(latency: Duration.zero),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('备份位置'), findsOneWidget);
    expect(find.textContaining('内存模式'), findsOneWidget);
    expect(find.text('导出备份'), findsWidgets);
  });

  testWidgets('导出备份后显示上次备份时间', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(
        settings: FakeSettingsRepository(latency: Duration.zero),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, '导出备份'));
    await tester.pumpAndSettle();
    expect(find.textContaining('上次备份'), findsOneWidget);
  });

  testWidgets('恢复要二次确认：取消不恢复，确认才恢复', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(
        settings: FakeSettingsRepository(latency: Duration.zero),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, '恢复'));
    await tester.pumpAndSettle();
    expect(find.text('从备份恢复？'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('从备份恢复？'), findsNothing);
    expect(find.text('已从备份恢复'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, '恢复'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '恢复'));
    await tester.pumpAndSettle();
    expect(find.text('已从备份恢复'), findsOneWidget);
  });
}
