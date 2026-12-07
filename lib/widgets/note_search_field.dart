import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class NoteSearchField extends StatelessWidget {
  const NoteSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 12),
          Icon(Icons.search_rounded, size: 18, color: colors.inkFaint),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('search-field'),
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: AppText.label(colors).copyWith(fontSize: 14, color: colors.ink),
              cursorColor: colors.accent,
              cursorWidth: 1.4,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Search notes…  بحث',
                hintStyle: AppText.label(colors)
                    .copyWith(fontSize: 14, color: colors.inkFaint),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox(width: 12);
              return SizedBox(
                width: 34,
                child: IconButton(
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: Icon(Icons.close_rounded, size: 16, color: colors.inkFaint),
                  splashRadius: 16,
                  tooltip: 'Clear search',
                  padding: EdgeInsets.zero,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
