import 'package:material_ui/material_ui.dart';

import '../ui/pages/settings_page.dart';
import '../ui/shell/park_shell.dart';
import '../ui/tokens/tokens.dart';

/// 命名路由表。参数用路径段（`/settings/<slug>`）或 [RouteSettings.arguments]。
abstract final class ParkRoutes {
  static const String shelf = '/shelf';
  static const String history = '/history';
  static const String downloads = '/downloads';
  static const String settings = '/settings';

  /// `/settings/appearance` 这类深链；[section] 取 `SettingsSection.slug`。
  static String settingsSection(SettingsSection section) =>
      '$settings/${section.slug}';
}

/// 路由生成器：把命名路由解析成「哪个 Tab + 哪个设置分组」。
///
/// 页面切换统一 220 ms `easeOutCubic` 淡入 + 轻微上移（`SPEC.md` 11.1）。
abstract final class ParkRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings routeSettings) {
    final String name = routeSettings.name ?? ParkRoutes.shelf;
    final Uri uri = Uri.parse(name);
    final String path = uri.path;

    ParkTab tab = ParkTab.shelf;
    SettingsSection? section;

    if (path == ParkRoutes.history) {
      tab = ParkTab.history;
    } else if (path == ParkRoutes.downloads) {
      tab = ParkTab.downloads;
    } else if (path.startsWith(ParkRoutes.settings)) {
      tab = ParkTab.settings;
      if (uri.pathSegments.length > 1) {
        section = SettingsSection.bySlug(uri.pathSegments[1]);
      }
    }

    // 显式参数优先于路径段（便于测试与代码内跳转）。
    final Object? arguments = routeSettings.arguments;
    if (arguments is ParkRouteArguments) {
      tab = arguments.tab ?? tab;
      section = arguments.settingsSection ?? section;
    } else if (arguments is SettingsSection) {
      section = arguments;
    }

    return _parkPage(
      ParkShell(initialTab: tab, initialSettingsSection: section),
      routeSettings,
    );
  }

  static Route<dynamic> _parkPage(Widget child, RouteSettings settings) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: ParkMotion.page,
      reverseTransitionDuration: ParkMotion.page,
      pageBuilder: (BuildContext context, Animation<double> animation,
              Animation<double> secondaryAnimation) =>
          child,
      transitionsBuilder: (BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget page) {
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: ParkMotion.pageCurve,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, ParkMotion.pageSlideFraction),
              end: Offset.zero,
            ).animate(curved),
            child: page,
          ),
        );
      },
    );
  }
}

/// 命名路由的类型化参数（`Navigator.pushNamed(context, name, arguments: …)`）。
class ParkRouteArguments {
  const ParkRouteArguments({this.tab, this.settingsSection});

  final ParkTab? tab;
  final SettingsSection? settingsSection;
}
