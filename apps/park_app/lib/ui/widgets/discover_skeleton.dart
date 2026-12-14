import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';
import 'skeleton.dart';

/// 发现页骨架屏（>400 ms 才显示，交给页面里的 `DelayedSkeleton`）。
class DiscoverSkeleton extends StatelessWidget {
  const DiscoverSkeleton({super.key});

  static const double _searchBarHeight = 48;
  static const double _cardWidth = 112;
  static const double _cardHeight = 160;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: ParkSpacing.page,
      physics: const NeverScrollableScrollPhysics(),
      children: <Widget>[
        const SkeletonBox(height: _searchBarHeight, borderRadius: ParkRadius.pillBorder),
        ParkSpacing.gapLg,
        const SkeletonBox(width: ParkSpacing.xxl * 3, height: ParkSpacing.lg),
        ParkSpacing.gapMd,
        SizedBox(
          height: _cardHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 3,
            separatorBuilder: (BuildContext context, int index) =>
                ParkSpacing.hGapMd,
            itemBuilder: (BuildContext context, int index) => const SizedBox(
              width: _cardWidth,
              child: SkeletonBox(
                height: _cardHeight,
                borderRadius: ParkRadius.cardBorder,
              ),
            ),
          ),
        ),
        ParkSpacing.gapLg,
        const SkeletonBox(width: ParkSpacing.xxl * 4, height: ParkSpacing.lg),
        ParkSpacing.gapMd,
        Row(
          children: <Widget>[
            const Expanded(child: SkeletonBox(height: ParkSpacing.xxl * 4)),
            ParkSpacing.hGapMd,
            const Expanded(child: SkeletonBox(height: ParkSpacing.xxl * 4)),
          ],
        ),
      ],
    );
  }
}
