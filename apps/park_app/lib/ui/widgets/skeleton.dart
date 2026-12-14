import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 骨架屏延迟器：短于 [delay]（默认 400 ms）的加载不显示骨架，避免闪烁
/// （`SPEC.md` 11.2「超过 400 ms 才显示骨架」）。
class DelayedSkeleton extends StatefulWidget {
  const DelayedSkeleton({
    super.key,
    required this.child,
    this.delay = ParkMotion.skeletonDelay,
  });

  final Widget child;
  final Duration delay;

  @override
  State<DelayedSkeleton> createState() => _DelayedSkeletonState();
}

class _DelayedSkeletonState extends State<DelayedSkeleton> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (!mounted) return;
      setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _visible ? widget.child : const SizedBox.shrink();
}

/// 一个会呼吸的灰色块（1.2 s 循环，`SPEC.md` 11.1）。
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width = double.infinity,
    this.height = ParkSpacing.lg,
    this.borderRadius = ParkRadius.cardBorder,
  });

  final double width;
  final double height;
  final BorderRadius borderRadius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ParkMotion.shimmer,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Brightness brightness = Theme.of(context).brightness;
    final Color base = ParkColors.skeletonBase(brightness);
    final Color highlight = ParkColors.skeletonHighlight(brightness);
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = _controller.value;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(-2 + 4 * t, 0),
              end: Alignment(-1 + 4 * t, 0),
              colors: <Color>[base, highlight, base],
            ),
          ),
          child: child,
        );
      },
      child: SizedBox(width: widget.width, height: widget.height),
    );
  }
}

/// 书架网格骨架。
class GridSkeleton extends StatelessWidget {
  const GridSkeleton({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: ParkSpacing.page,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: ParkSpacing.md,
        crossAxisSpacing: ParkSpacing.md,
        childAspectRatio: ParkLayers.coverAspect,
      ),
      itemCount: count,
      itemBuilder: (BuildContext context, int index) => const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: SkeletonBox(borderRadius: ParkRadius.coverBorder)),
          ParkSpacing.gapSm,
          SkeletonBox(height: ParkSpacing.lg),
        ],
      ),
    );
  }
}

/// 列表（历史 / 下载 / 书架列表模式）骨架。
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.count = 5});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: ParkSpacing.page,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      separatorBuilder: (BuildContext context, int index) =>
          ParkSpacing.gapMd,
      itemBuilder: (BuildContext context, int index) => Row(
        children: <Widget>[
          const SkeletonBox(
            width: ParkGrid.rowCoverWidth,
            height: ParkGrid.rowCoverHeight,
            borderRadius: ParkRadius.coverBorder,
          ),
          ParkSpacing.hGapMd,
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonBox(height: ParkSpacing.lg),
                ParkSpacing.gapSm,
                SkeletonBox(height: ParkSpacing.md, width: ParkSpacing.xxl * 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
