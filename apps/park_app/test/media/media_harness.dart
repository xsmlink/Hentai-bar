import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/domain/models/app_settings.dart';

/// 媒体页测试用的统一窗口：逻辑 800 x 1200，竖向空间足够放两页。
void useMediaSurface(
  WidgetTester tester, {
  Size size = const Size(800, 1200),
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 把单个阅读器页放进深色主题的 MaterialApp（与 App 主题同源）。
Future<void> pumpMediaPage(WidgetTester tester, Widget page) async {
  useMediaSurface(tester);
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
