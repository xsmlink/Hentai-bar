import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../media/image/image_pipeline.dart';
import '../../media/image/image_slicer.dart';
import '../tokens/tokens.dart';

/// 漫画单页：按 4000 px 切片逐片铺版（`SPEC.md` 8.1 第 3 / 4 条）。
///
/// 解码与裁边判定都在 [PreparedImage] 里，这里只负责「画」：
/// 每片的宽高比 = 裁边后宽度 / 该片裁边后高度，所以整页高度会自动扣掉白边。
class MediaPageTile extends StatelessWidget {
  const MediaPageTile({
    super.key,
    required this.image,
    this.pageNumber,
    this.loading = false,
    this.defaultAspectRatio = 3 / 4,
  });

  /// 已预备好的图；为空时按 [loading] 画占位。
  final PreparedImage? image;
  final int? pageNumber;
  final bool loading;

  /// 尚未解码时的占位比例（宽 / 高）。
  final double defaultAspectRatio;

  @override
  Widget build(BuildContext context) {
    final PreparedImage? ready = image;
    if (ready == null) return _Placeholder(aspectRatio: defaultAspectRatio, loading: loading);

    final List<Widget> slices = <Widget>[];
    for (int i = 0; i < ready.slices.length; i++) {
      slices.add(
        _SliceView(
          image: ready,
          slice: ready.slices[i],
          index: i,
          pageNumber: pageNumber,
        ),
      );
    }
    return Column(children: slices);
  }

  /// 整页显示高度（像素，已扣白边）。测试与布局估算共用。
  static int displayHeightOf(PreparedImage image) => image.displayHeight;
}

/// 一片图（>4000 px 的图会有多片）。
class _SliceView extends StatelessWidget {
  const _SliceView({
    required this.image,
    required this.slice,
    required this.index,
    this.pageNumber,
  });

  final PreparedImage image;
  final ImageSlice slice;
  final int index;
  final int? pageNumber;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isFirst = index == 0;
    final bool isLast = index == image.slices.length - 1;
    final int insetV = (isFirst ? image.insets.top : 0) +
        (isLast ? image.insets.bottom : 0);
    final int height = slice.height - insetV < 1 ? 1 : slice.height - insetV;
    final double aspect = image.displayWidth / height;

    return AspectRatio(
      aspectRatio: aspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant,
              width: ParkLayers.hairline,
            ),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (image.slices.length > 1)
              Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(ParkSpacing.sm),
                  child: Text(
                    '${index + 1}/${image.slices.length} 片',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            // 有真实位图就画图；没有（合成解码/未解码）才画占位
            if (image.raster != null)
              CustomPaint(
                painter: _SlicePainter(
                  raster: image.raster!,
                  slice: slice,
                  insetTop: isFirst ? image.insets.top : 0,
                  insetBottom: isLast ? image.insets.bottom : 0,
                ),
                size: Size.infinite,
              )
            else
              Center(
                child: Text(
                  pageNumber == null ? '—' : 'P$pageNumber',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (!image.insets.isZero)
              Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: const EdgeInsets.all(ParkSpacing.sm),
                  child: Icon(
                    Icons.crop_free_rounded,
                    size: ParkIconSize.sm,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 把整张位图里属于这一片的行画到当前格子里（`drawImageRect` 裁剪）。
class _SlicePainter extends CustomPainter {
  const _SlicePainter({
    required this.raster,
    required this.slice,
    required this.insetTop,
    required this.insetBottom,
  });

  final ui.Image raster;
  final ImageSlice slice;
  final int insetTop;
  final int insetBottom;

  @override
  void paint(Canvas canvas, Size size) {
    final double top = (slice.top + insetTop).toDouble().clamp(0, raster.height.toDouble());
    final double height =
        (slice.height - insetTop - insetBottom).toDouble().clamp(1, raster.height - top);
    if (size.width <= 0 || size.height <= 0) return;
    canvas.drawImageRect(
      raster,
      Rect.fromLTWH(0, top, raster.width.toDouble(), height),
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_SlicePainter oldDelegate) =>
      oldDelegate.raster != raster ||
      oldDelegate.slice != slice ||
      oldDelegate.insetTop != insetTop ||
      oldDelegate.insetBottom != insetBottom;
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.aspectRatio, required this.loading});

  final double aspectRatio;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant,
              width: ParkLayers.hairline,
            ),
          ),
        ),
        child: Center(
          child: Text(
            loading ? '载入中…' : '—',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}
