import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/routes.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/ui/pages/search_page.dart';
import 'package:park_app/ui/pages/settings_page.dart';
import 'package:park_app/ui/shell/park_shell.dart';

import 'support/harness.dart';

void main() {
  test('路由名与参数：settings 深链格式与 slug 解析', () {
    expect(ParkRoutes.shelf, '/shelf');
    expect(
      ParkRoutes.settingsSection(SettingsSection.appearance),
      '/settings/appearance',
    );
    expect(SettingsSection.bySlug('about'), SettingsSection.about);
    expect(SettingsSection.bySlug('nope'), isNull);
    for (final SettingsSection section in SettingsSection.values) {
      expect(SettingsSection.bySlug(section.slug), section);
    }
  });

  test('内容路由：work / read 的生成与解析互逆', () {
    final String work = ParkRoutes.work('src-demo-comic', 'work-deep-space');
    expect(work, '/work/src-demo-comic/work-deep-space');
    final ({String sourceId, String workId})? parsed = ParkRoutes.parseWork(work);
    expect(parsed!.sourceId, 'src-demo-comic');
    expect(parsed.workId, 'work-deep-space');
    expect(ParkRoutes.parseWork('/work/a'), isNull);
    expect(ParkRoutes.parseWork('/shelf'), isNull);

    final String read = ParkRoutes.read('s', 'w', 'c');
    expect(ParkRoutes.parseRead(read)!.chapterId, 'c');
    // 需要转义的 id 也能往返。
    final String odd = ParkRoutes.work('a b', 'x/y');
    expect(ParkRoutes.parseWork(odd)!.workId, 'x/y');
  });

  testWidgets('搜索是一整页（从发现页搜索框进入，不占底部 Tab）', (WidgetTester tester) async {
    final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ProviderScope(
      overrides: fastOverrides(),
      child: MaterialApp(
        navigatorKey: navKey,
        theme: buildParkTheme(accent: AccentId.indigo, brightness: Brightness.light),
        onGenerateRoute: ParkRouter.onGenerateRoute,
        initialRoute: ParkRoutes.discovery,
      ),
    ));
    await tester.pumpAndSettle();

    navKey.currentState!.pushNamed(ParkRoutes.search);
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
  });

  testWidgets('onGenerateRoute：命名路由落到对应 Tab', (WidgetTester tester) async {
    final Map<String, ParkTab> expected = <String, ParkTab>{
      ParkRoutes.shelf: ParkTab.shelf,
      ParkRoutes.discovery: ParkTab.discovery,
      ParkRoutes.downloads: ParkTab.downloads,
      ParkRoutes.settings: ParkTab.settings,
      '/nope': ParkTab.discovery, // 未知路由回落发现页，不崩
    };

    for (final MapEntry<String, ParkTab> entry in expected.entries) {
      useTallSurface(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: fastOverrides(),
          child: MaterialApp(
            key: ValueKey<String>(entry.key),
            themeMode: ThemeMode.dark,
            theme: buildParkTheme(
              accent: AccentId.indigo,
              brightness: Brightness.dark,
            ),
            initialRoute: entry.key,
            onGenerateRoute: ParkRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ParkShell shell = tester.widget<ParkShell>(find.byType(ParkShell));
      expect(shell.initialTab, entry.value, reason: '路由 ${entry.key}');
    }
  });

  testWidgets('深链 /settings/reading 把分组参数传给设置页', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fastOverrides(),
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          theme: buildParkTheme(
            accent: AccentId.indigo,
            brightness: Brightness.dark,
          ),
          initialRoute: ParkRoutes.settingsSection(SettingsSection.reading),
          onGenerateRoute: ParkRouter.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('默认翻页'), findsOneWidget);
    expect(find.text('裁白边'), findsOneWidget);
  });

  testWidgets('深链 /settings/about 直接落到设置页的关于分组', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fastOverrides(),
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          theme: buildParkTheme(
            accent: AccentId.indigo,
            brightness: Brightness.dark,
          ),
          initialRoute: ParkRoutes.settingsSection(SettingsSection.about),
          onGenerateRoute: ParkRouter.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('源插件协议'), findsOneWidget);
    expect(find.text('开源许可'), findsOneWidget);
  });
}
