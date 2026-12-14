import 'package:material_ui/material_ui.dart';

import '../../media/novel/novel_models.dart';
import '../tokens/tokens.dart';

/// 小说字号 / 行距面板（底部弹出，`SPEC.md` 8.2「排版」）。
///
/// 只发事件，不自己存状态：真实排版参数在阅读器页里。
class MediaReadingPanel extends StatelessWidget {
  const MediaReadingPanel({
    super.key,
    required this.typography,
    required this.onFontSizeStep,
    required this.onLineHeight,
  });

  final NovelTypography typography;

  /// +1 / −1 档字号。
  final ValueChanged<int> onFontSizeStep;
  final ValueChanged<double> onLineHeight;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(ParkSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('排版', style: theme.textTheme.titleMedium),
            ParkSpacing.gapMd,
            Row(
              children: <Widget>[
                Text('字号', style: theme.textTheme.bodyLarge),
                const Spacer(),
                IconButton(
                  tooltip: '字号减一',
                  onPressed: typography.fontSize <= NovelTypography.minFontSize
                      ? null
                      : () => onFontSizeStep(-1),
                  icon: const Icon(Icons.text_decrease_rounded),
                ),
                SizedBox(
                  width: ParkSpacing.xxl,
                  child: Text(
                    typography.fontSize.toStringAsFixed(0),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                IconButton(
                  tooltip: '字号加一',
                  onPressed: typography.fontSize >= NovelTypography.maxFontSize
                      ? null
                      : () => onFontSizeStep(1),
                  icon: const Icon(Icons.text_increase_rounded),
                ),
              ],
            ),
            ParkSpacing.gapSm,
            Row(
              children: <Widget>[
                Text('行距', style: theme.textTheme.bodyLarge),
                const Spacer(),
                Text(
                  typography.lineHeight.toStringAsFixed(1),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            Slider(
              value: typography.lineHeight,
              min: NovelTypography.minLineHeight,
              max: NovelTypography.maxLineHeight,
              divisions: 6,
              onChanged: onLineHeight,
            ),
            Text(
              '字号 ${NovelTypography.minFontSize.toStringAsFixed(0)}–'
              '${NovelTypography.maxFontSize.toStringAsFixed(0)}，'
              '行距 ${NovelTypography.minLineHeight.toStringAsFixed(1)}–'
              '${NovelTypography.maxLineHeight.toStringAsFixed(1)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
