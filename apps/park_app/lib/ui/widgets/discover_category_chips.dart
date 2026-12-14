import 'package:material_ui/material_ui.dart';

import '../../domain/models/discovery_feed.dart';
import '../tokens/tokens.dart';

/// 分类选择：全部 / 漫画 / 小说 / 视频。
///
/// 只发「选了哪个分类」，加载与过滤都在页面里；切换不会重新请求仓库。
class DiscoverCategoryChips extends StatelessWidget {
  const DiscoverCategoryChips({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final DiscoveryCategory selected;
  final ValueChanged<DiscoveryCategory> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: ParkSpacing.page,
      child: Row(
        children: <Widget>[
          for (final DiscoveryCategory category in DiscoveryCategory.values)
            Padding(
              padding: const EdgeInsets.only(right: ParkSpacing.sm),
              child: ChoiceChip(
                label: Text(category.label),
                selected: category == selected,
                onSelected: (bool _) => onChanged(category),
              ),
            ),
        ],
      ),
    );
  }
}
