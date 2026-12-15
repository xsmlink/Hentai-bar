import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/providers.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/data/fake/demo_content_session.dart';
import 'package:park_app/data/fake/fake_discovery_repository.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/catalog_source.dart';
import 'package:park_app/domain/repositories/catalog_repository.dart';
import 'package:park_app/domain/repositories/downloads_repository.dart';
import 'package:park_app/domain/repositories/library_repository.dart';
import 'package:park_app/domain/repositories/progress_repository.dart';
import 'package:park_app/domain/repositories/settings_repository.dart';

/// 测试用的「零延迟」仓库注入，避免每个用例都等 40 ms 的假 IO。
/// 内存源目录：测试里不让「我的/收藏」的源筛选去碰真实目录（会读资产/网络）。
class EmptyCatalogRepository implements CatalogRepository {
  @override
  Future<List<CatalogSource>> all() async => const <CatalogSource>[];
  @override
  Future<void> install(String key) async {}
  @override
  Future<void> uninstall(String key) async {}
  @override
  Future<String?> scriptOf(String key) async => null;
  @override
  Future<void> setEnabled(String key, {required bool enabled}) async {}
}

List<Override> fastOverrides({
  LibraryRepository? library,
  ProgressRepository? progress,
  DownloadsRepository? downloads,
  SettingsRepository? settings,
}) {
  return <Override>[
    catalogRepositoryProvider.overrideWithValue(EmptyCatalogRepository()),
    // 测试里用固定的演示 feed 与会话；生产默认是「只认真实已安装源」
    discoveryRepositoryProvider.overrideWithValue(FakeDiscoveryRepository(latency: Duration.zero)),
    contentSessionProvider.overrideWithValue(DemoContentSession()),
    libraryRepositoryProvider.overrideWithValue(
      library ?? FakeLibraryRepository(latency: Duration.zero),
    ),
    progressRepositoryProvider.overrideWithValue(
      progress ?? FakeProgressRepository(latency: Duration.zero),
    ),
    downloadsRepositoryProvider.overrideWithValue(
      downloads ?? FakeDownloadsRepository(latency: Duration.zero),
    ),
    settingsRepositoryProvider.overrideWithValue(
      settings ?? FakeSettingsRepository(latency: Duration.zero),
    ),
  ];
}

/// 测试窗口：逻辑分辨率放大到 820x1800，避免列表懒加载把下半页藏起来。
void useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(820, 1800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// 单页测试：页面放进带深色主题的 MaterialApp。
Future<void> pumpParkPage(
  WidgetTester tester,
  Widget page, {
  List<Override>? overrides,
  RouteFactory? onGenerateRoute,
}) async {
  useTallSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides ?? fastOverrides(),
      child: MaterialApp(
        themeMode: ThemeMode.dark,
        theme: buildParkTheme(
          accent: AccentId.indigo,
          brightness: Brightness.dark,
        ),
        home: page,
        onGenerateRoute: onGenerateRoute,
      ),
    ),
  );
}

/// 整壳测试（主题 / 路由 / 底部导航）。
Future<void> pumpParkApp(
  WidgetTester tester, {
  List<Override>? overrides,
}) async {
  useTallSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides ?? fastOverrides(),
      child: const ParkApp(),
    ),
  );
}

/// 取当前生效的 ColorScheme（用于主题断言）。
ColorScheme schemeOf(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme;
