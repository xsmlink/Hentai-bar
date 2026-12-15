import 'package:material_ui/material_ui.dart';

import '../domain/models/app_settings.dart';
import '../ui/tokens/tokens.dart';

/// 由设置生成的全局主题。
///
/// - 颜色一律走 `ColorScheme.fromSeed`（`SPEC.md` 11.1），seed 来自强调色预设；
/// - 字号 / 行高 / 圆角 / 间距全部取 Token，组件里不再出现魔法数；
/// - **浅色是默认**（[AppearanceMode.light]）；深色是同一套 seed 的另一亮度，纯黑底。
ThemeData buildParkTheme({
  required AccentId accent,
  required Brightness brightness,
  FontSizePreset fontSize = FontSizePreset.standard,
  DensityLevel density = DensityLevel.standard,
}) {
  final AccentPreset preset = ParkAccents.of(accent);
  ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: preset.seed,
    brightness: brightness,
  );
  // 深色按 HentaiPark 截图的层次来：纯黑底 + 两档灰面 + 细描边，不用阴影。
  if (brightness == Brightness.dark) {
    scheme = scheme.copyWith(
      surface: ParkColors.darkBase,
      surfaceContainerLowest: ParkColors.darkBase,
      surfaceContainerLow: ParkColors.darkSurface,
      surfaceContainer: ParkColors.darkSurface,
      surfaceContainerHigh: ParkColors.darkSurfaceHigh,
      surfaceContainerHighest: ParkColors.darkSurfaceHigh,
      outlineVariant: ParkColors.darkOutline,
      onSurfaceVariant: ParkColors.darkTextSecondary,
    );
  } else {
    scheme = scheme.copyWith(
      surface: ParkColors.lightBase,
      surfaceContainerLowest: ParkColors.lightSurface,
      surfaceContainerLow: ParkColors.lightSurface,
      surfaceContainer: ParkColors.lightSurface,
      surfaceContainerHigh: ParkColors.lightSurfaceHigh,
      surfaceContainerHighest: ParkColors.lightSurfaceHigh,
      outlineVariant: ParkColors.lightOutline,
      onSurfaceVariant: ParkColors.lightTextSecondary,
    );
  }
  final ThemeData base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final TextTheme text = _buildTextTheme(
    base.textTheme,
    scheme,
    fontSize.scale,
  );
  final double hairline = ParkLayers.hairline;
  final BorderSide outline = BorderSide(
    color: scheme.outlineVariant,
    width: hairline,
  );

  return base.copyWith(
    textTheme: text,
    visualDensity: ParkDensity.visualDensity(density),
    scaffoldBackgroundColor: brightness == Brightness.dark
        ? ParkColors.darkBase
        : ParkColors.lightBase,
    appBarTheme: AppBarTheme(
      backgroundColor: brightness == Brightness.dark
          ? ParkColors.darkBase
          : ParkColors.lightBase,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: scheme.surfaceTint,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.headlineSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
      ),
      shape: Border(bottom: outline),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: scheme.surfaceTint,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: ParkRadius.cardBorder,
        side: outline,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: scheme.surfaceTint,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: ParkRadius.panelBorder,
        side: outline,
      ),
      titleTextStyle: text.titleMedium?.copyWith(color: scheme.onSurface),
      contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: scheme.surfaceTint,
      indicatorColor: scheme.secondaryContainer,
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll<TextStyle?>(
        text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
    ),
    dividerTheme: DividerThemeData(color: outline.color, thickness: hairline),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.onSurface,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: scheme.primary,
      dividerColor: scheme.outlineVariant,
      labelStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      unselectedLabelStyle: text.titleMedium,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(
        horizontal: ParkSpacing.lg,
        vertical: ParkSpacing.xs,
      ),
      iconColor: scheme.onSurfaceVariant,
      titleTextStyle: text.bodyLarge?.copyWith(color: scheme.onSurface),
      subtitleTextStyle:
          text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: ParkRadius.buttonBorder,
        ),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: ParkRadius.buttonBorder,
        ),
        side: outline,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: ParkRadius.buttonBorder,
        ),
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: const RoundedRectangleBorder(
          borderRadius: ParkRadius.buttonBorder,
        ),
        textStyle: text.bodyMedium,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearMinHeight: ParkSpacing.xs,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      behavior: SnackBarBehavior.floating,
      shape: const RoundedRectangleBorder(
        borderRadius: ParkRadius.buttonBorder,
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: ParkPageTransitionsBuilder(),
        TargetPlatform.iOS: ParkPageTransitionsBuilder(),
        TargetPlatform.linux: ParkPageTransitionsBuilder(),
        TargetPlatform.macOS: ParkPageTransitionsBuilder(),
        TargetPlatform.windows: ParkPageTransitionsBuilder(),
      },
    ),
  );
}

TextTheme _buildTextTheme(TextTheme base, ColorScheme scheme, double scale) {
  TextStyle? sized(
    TextStyle? style,
    double size, {
    double height = ParkLineHeight.body,
    FontWeight weight = FontWeight.w400,
    Color? color,
  }) {
    return style?.copyWith(
      fontSize: size * scale,
      height: height,
      fontWeight: weight,
      color: color,
    );
  }

  return base.copyWith(
    displaySmall: sized(
      base.displaySmall,
      ParkFontSize.display,
      weight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    headlineSmall: sized(
      base.headlineSmall,
      ParkFontSize.headline,
      weight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    titleMedium: sized(
      base.titleMedium,
      ParkFontSize.title,
      weight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    titleSmall: sized(
      base.titleSmall,
      ParkFontSize.body,
      weight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    bodyLarge: sized(
      base.bodyLarge,
      ParkFontSize.body,
      color: scheme.onSurface,
    ),
    bodyMedium: sized(
      base.bodyMedium,
      ParkFontSize.bodySmall,
      color: scheme.onSurfaceVariant,
    ),
    bodySmall: sized(
      base.bodySmall,
      ParkFontSize.aux,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: sized(
      base.labelLarge,
      ParkFontSize.body,
      weight: FontWeight.w600,
    ),
    labelMedium: sized(base.labelMedium, ParkFontSize.bodySmall),
    labelSmall: sized(base.labelSmall, ParkFontSize.aux),
  );
}

/// 页面切换：220 ms `easeOutCubic`，淡入 + 轻微上移（`SPEC.md` 11.1）。
class ParkPageTransitionsBuilder extends PageTransitionsBuilder {
  const ParkPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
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
        child: child,
      ),
    );
  }
}
