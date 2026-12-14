import 'package:material_ui/material_ui.dart';

import '../../domain/models/failure_copy.dart';
import '../tokens/tokens.dart';

/// 错误态：人话 + 重试按钮（`SPEC.md` 11.2「错误码不直接暴露」）。
///
/// 注意：这里刻意不接受任何 `Exception` / 错误码，调用方只传一段人话，
/// 避免把 `toString()` 漏到界面上。
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.onRetry,
    this.message = FailureCopy.generic,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: ParkSpacing.page,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.cloud_off_outlined,
              size: ParkSpacing.xxl,
              color: theme.colorScheme.error,
            ),
            ParkSpacing.gapMd,
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            ParkSpacing.gapLg,
            FilledButton(
              onPressed: onRetry,
              child: const Text(FailureCopy.retry),
            ),
          ],
        ),
      ),
    );
  }
}
