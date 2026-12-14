import 'package:material_ui/material_ui.dart';

import '../../domain/models/app_settings.dart';
import 'color_tokens.dart';

/// 一套强调色预设：身份（[id]）+ 展示名（[label]）+ seed 色。
class AccentPreset {
  const AccentPreset({
    required this.id,
    required this.label,
    required this.seed,
  });

  final AccentId id;
  final String label;
  final Color seed;
}

/// 6 套预设（`SPEC.md` 11.1）。这里的 [Color] 全部来自 `color_tokens.dart`。
abstract final class ParkAccents {
  static const List<AccentPreset> all = <AccentPreset>[
    AccentPreset(id: AccentId.indigo, label: '靛青', seed: ParkColors.indigo),
    AccentPreset(id: AccentId.tealInk, label: '黛青', seed: ParkColors.tealInk),
    AccentPreset(id: AccentId.moss, label: '苔绿', seed: ParkColors.moss),
    AccentPreset(id: AccentId.violet, label: '绛紫', seed: ParkColors.violet),
    AccentPreset(id: AccentId.amber, label: '琥珀', seed: ParkColors.amber),
    AccentPreset(
      id: AccentId.graphite,
      label: '石墨',
      seed: ParkColors.graphite,
    ),
  ];

  /// 按 id 取预设；未知 id 回落到第一套（防御旧备份）。
  static AccentPreset of(AccentId id) {
    for (final AccentPreset preset in all) {
      if (preset.id == id) return preset;
    }
    return all.first;
  }
}
