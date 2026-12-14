import 'package:material_ui/material_ui.dart';

import '../../domain/models/search_result.dart';
import '../tokens/tokens.dart';

/// 搜索输入框：只有提交（回车 / 点「搜索」）才真正查询。
class SearchInputField extends StatelessWidget {
  const SearchInputField({
    super.key,
    required this.controller,
    required this.onSubmit,
    this.autoFocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmit;
  final bool autoFocus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: ParkSpacing.page,
      child: TextField(
        controller: controller,
        autofocus: autoFocus,
        textInputAction: TextInputAction.search,
        onSubmitted: onSubmit,
        decoration: InputDecoration(
          hintText: SearchCopy.hint,
          prefixIcon: const Icon(Icons.search_rounded),
          isDense: true,
          border: const OutlineInputBorder(
            borderRadius: ParkRadius.buttonBorder,
          ),
          suffixIcon: Padding(
            padding: const EdgeInsets.only(right: ParkSpacing.xs),
            child: TextButton(
              onPressed: () => onSubmit(controller.text),
              child: const Text(SearchCopy.submit),
            ),
          ),
        ),
      ),
    );
  }
}
