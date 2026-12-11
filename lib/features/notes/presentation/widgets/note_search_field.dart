import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// The search row: an icon, a bare field and a clear key, sitting on a
/// hairline. It is a line of a device, not a rounded box.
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
    final l10n = AppLocalizations.of(context);

    return Container(
      height: 46,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: Space.gutter),
          Icon(Icons.search_rounded, size: 18, color: colors.ink3),
          const SizedBox(width: Space.s12),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('search-field'),
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: AppText.previewBase.copyWith(
                fontSize: 15,
                height: 1.4,
                color: colors.ink,
              ),
              cursorColor: colors.signal,
              cursorWidth: 1.4,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: l10n.searchNotes,
                hintStyle: AppText.previewBase.copyWith(
                  fontSize: 15,
                  height: 1.4,
                  color: colors.ink3,
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) {
                return const SizedBox(width: Space.gutter);
              }
              return SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: colors.ink2,
                  ),
                  splashRadius: 16,
                  tooltip: l10n.clearSearch,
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
