import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/app_settings.dart';
import 'providers.dart';
import 'routes.dart';
import 'theme.dart';

/// 应用根组件：`ProviderScope` 在 `main.dart` 里，这里只负责「设置 → 主题 + 路由」。
///
/// **浅色是默认**（[AppSettings.appearance] 默认 [AppearanceMode.light]），深色可选。
class ParkApp extends ConsumerStatefulWidget {
  const ParkApp({super.key});

  @override
  ConsumerState<ParkApp> createState() => _ParkAppState();
}

class _ParkAppState extends ConsumerState<ParkApp> {
  @override
  void initState() {
    super.initState();
    // 开 App 时按设置自动检查一次订阅（每个进程只跑一次，失败静默）。
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final AppSettings settings = ref.read(settingsProvider).valueOrNull ?? const AppSettings();
      if (!settings.autoCheckUpdates) return;
      ref.read(subscriptionsProvider.notifier).checkUpdates().catchError((Object _) => 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = ref.watch(settingsProvider).valueOrNull ?? const AppSettings();

    return MaterialApp(
      title: 'Park',
      debugShowCheckedModeBanner: false,
      themeMode: switch (settings.appearance) {
        AppearanceMode.dark => ThemeMode.dark,
        AppearanceMode.light => ThemeMode.light,
        AppearanceMode.system => ThemeMode.system,
      },
      theme: buildParkTheme(
        accent: settings.accent,
        brightness: Brightness.light,
        fontSize: settings.fontSize,
        density: settings.density,
      ),
      darkTheme: buildParkTheme(
        accent: settings.accent,
        brightness: Brightness.dark,
        fontSize: settings.fontSize,
        density: settings.density,
      ),
      initialRoute: ParkRoutes.discovery,
      onGenerateRoute: ParkRouter.onGenerateRoute,
    );
  }
}
