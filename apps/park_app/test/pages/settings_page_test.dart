import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/ui/pages/settings_page.dart';

import '../support/harness.dart';

void main() {
  testWidgets('设置：六个分组都在', (WidgetTester tester) async {
    await pumpParkPage(tester, const SettingsPage());
    await tester.pumpAndSettle();

    for (final SettingsSection section in SettingsSection.values) {
      expect(
        find.text(section.label),
        findsWidgets,
        reason: '缺少分组：${section.label}',
      );
    }
  });

  testWidgets('设置：切换强调色会写回仓库', (WidgetTester tester) async {
    final FakeSettingsRepository repo =
        FakeSettingsRepository(latency: Duration.zero);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(settings: repo),
    );
    await tester.pumpAndSettle();

    expect(repo.settings.accent, AccentId.indigo);

    await tester.tap(find.byTooltip('绛紫'));
    await tester.pumpAndSettle();

    expect(repo.settings.accent, AccentId.violet);
    expect(repo.saveCount, 1);
  });

  testWidgets('设置：主题模式与裁白边都能改并持久化', (WidgetTester tester) async {
    final FakeSettingsRepository repo =
        FakeSettingsRepository(latency: Duration.zero);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(settings: repo),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(repo.settings.appearance, AppearanceMode.dark);

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(repo.settings.appearance, AppearanceMode.light);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(repo.settings.cropMargins, isFalse);
    expect(repo.saveCount, 3);
  });

  testWidgets('设置：清理缓存给出人话提示', (WidgetTester tester) async {
    final FakeSettingsRepository repo = FakeSettingsRepository(
      latency: Duration.zero,
      cacheBytes: 42 * 1024 * 1024,
    );
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(settings: repo),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('清理'));
    await tester.tap(find.text('清理'));
    await tester.pumpAndSettle();

    expect(find.textContaining('已释放'), findsOneWidget);
    expect(repo.cacheBytes, 0);
  });

  testWidgets('设置：导出备份后显示备份时间', (WidgetTester tester) async {
    final FakeSettingsRepository repo =
        FakeSettingsRepository(latency: Duration.zero);
    await pumpParkPage(
      tester,
      const SettingsPage(),
      overrides: fastOverrides(settings: repo),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.widgetWithText(FilledButton, '导出备份'));
    await tester.tap(find.widgetWithText(FilledButton, '导出备份'));
    await tester.pumpAndSettle();

    expect(find.text('备份已生成'), findsOneWidget);
    expect(await repo.lastBackupAt(), isNotNull);
  });
}
