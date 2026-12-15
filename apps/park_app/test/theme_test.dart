import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/park_app.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/ui/tokens/tokens.dart';

import 'support/harness.dart';

void main() {
  testWidgets('浅色是默认主题', (WidgetTester tester) async {
    await pumpParkApp(tester);
    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);

    final BuildContext context = tester.element(find.byType(NavigationBar));
    expect(Theme.of(context).brightness, Brightness.light);
  });

  testWidgets('切换强调色后 colorScheme.primary 变化', (WidgetTester tester) async {
    await pumpParkApp(tester);
    await tester.pumpAndSettle();

    final Color before = schemeOf(tester).primary;

    // 进设置页（底部导航第 4 项）。
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    // 我的页是入口列表：先点「外观」进外观页，强调色在那里
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('绛紫'));
    await tester.pumpAndSettle();

    final Color after = schemeOf(tester).primary;
    expect(after, isNot(before));
    expect(
      after,
      ColorScheme.fromSeed(
        seedColor: ParkColors.violet,
        brightness: schemeOf(tester).brightness,
      ).primary,
    );
  });

  testWidgets('字号预设影响全局文字缩放', (WidgetTester tester) async {
    await pumpParkApp(tester);
    await tester.pumpAndSettle();

    final BuildContext context = tester.element(find.byType(NavigationBar));
    final double before = Theme.of(context).textTheme.bodyMedium!.fontSize!;

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text('外观'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('大'));
    await tester.pumpAndSettle();

    final BuildContext after = tester.element(find.byType(NavigationBar));
    final double scaled = Theme.of(after).textTheme.bodyMedium!.fontSize!;
    expect(scaled, greaterThan(before));
  });

  test('6 套强调色预设齐全且都有 seed', () {
    expect(ParkAccents.all.length, 6);
    expect(
      ParkAccents.all.map((AccentPreset p) => p.label).toList(),
      <String>['靛青', '黛青', '苔绿', '绛紫', '琥珀', '石墨'],
    );
    for (final AccentPreset preset in ParkAccents.all) {
      expect(preset.seed.a, 1.0);
    }
  });

  test('设置默认值：浅色 / 靛青 / 标准字号 / 3 并发 / 仅 Wi-Fi', () {
    const AppSettings settings = AppSettings();
    expect(settings.appearance, AppearanceMode.light);
    expect(settings.accent, AccentId.indigo);
    expect(settings.fontSize, FontSizePreset.standard);
    expect(settings.concurrency, 3);
    expect(settings.wifiOnlyDownloads, isTrue);
    expect(settings.readerLineHeight, inInclusiveRange(1.7, 1.9));
  });

  test('搜索历史：JSON 往返、去重、上限 20', () {
    final AppSettings s = const AppSettings()
        .copyWith(searchHistory: <String>['a', 'b', 'a', 'c']);
    final AppSettings back = AppSettings.fromJson(s.toJson());
    expect(back.searchHistory, <String>['a', 'b', 'c'], reason: '解析时去重');

    final List<String> many = <String>[for (int i = 0; i < 30; i++) 'q$i'];
    final AppSettings capped =
        AppSettings.fromJson(<String, Object?>{'searchHistory': many});
    expect(capped.searchHistory.length, 20);
    expect(capped.searchHistory.first, 'q0');
  });

  test('设置 JSON 往返与容错', () {
    const AppSettings settings = AppSettings(
      accent: AccentId.moss,
      appearance: AppearanceMode.light,
      cropMargins: false,
    );
    final AppSettings restored = AppSettings.fromJson(settings.toJson());
    expect(restored, settings);

    // 未知值回落默认，不抛异常。
    final AppSettings fallback = AppSettings.fromJson(<String, Object?>{
      'accent': 'not-a-color',
      'readerLineHeight': 4.2,
    });
    expect(fallback.accent, AccentId.indigo);
    expect(fallback.readerLineHeight, 1.9);
  });

  testWidgets('应用层 provider 变更会驱动主题重建', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: fastOverrides(
          settings: FakeSettingsRepository(
            latency: Duration.zero,
            initial: const AppSettings(accent: AccentId.amber),
          ),
        ),
        child: const ParkApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      schemeOf(tester).primary,
      ColorScheme.fromSeed(
        seedColor: ParkColors.amber,
        brightness: schemeOf(tester).brightness,
      ).primary,
    );
  });
}
