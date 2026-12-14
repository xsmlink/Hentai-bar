import 'package:material_ui/material_ui.dart';

import '../../domain/models/app_settings.dart';
import 'spacing_tokens.dart';

/// 密度 Token：把 [DensityLevel] 翻译成 Material 的 [VisualDensity] 与行内边距，
/// 组件里不写具体的 -2 / 0 / 2。
abstract final class ParkDensity {
  static VisualDensity visualDensity(DensityLevel level) => switch (level) {
        DensityLevel.compact => VisualDensity.compact,
        DensityLevel.standard => VisualDensity.standard,
        DensityLevel.comfortable => VisualDensity.comfortable,
      };

  /// 列表行的纵向内边距。
  static double rowVertical(DensityLevel level) => switch (level) {
        DensityLevel.compact => ParkSpacing.sm,
        DensityLevel.standard => ParkSpacing.md,
        DensityLevel.comfortable => ParkSpacing.lg,
      };

  /// 网格间距。
  static double gridGap(DensityLevel level) => switch (level) {
        DensityLevel.compact => ParkSpacing.sm,
        DensityLevel.standard => ParkSpacing.md,
        DensityLevel.comfortable => ParkSpacing.lg,
      };
}
