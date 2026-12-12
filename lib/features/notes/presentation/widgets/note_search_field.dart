import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The search field: a pill on the page, a hint, and the glass at its far
/// end, where the clear key takes its place once there is something to clear.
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
    final radius = BorderRadius.circular(Radii.pill);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s12,
        Space.gutter,
        Space.s12,
      ),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: colors.panelHi,
          borderRadius: radius,
          border: Border.all(color: colors.line),
        ),
        child: Row(
          children: <Widget>[
            const SizedBox(width: Space.s20),
            Expanded(
              child: TextField(
                key: const ValueKey<String>('search-field'),
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: AppText.previewBase.copyWith(
                  fontSize: AppTypeSize.s15,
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
                    fontSize: AppTypeSize.s15,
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
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: Space.s8,
                      end: Space.s20,
                    ),
                    child: Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: colors.ink3,
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: Space.s4,
                    end: Space.s8,
                  ),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton(
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: colors.ink2,
                      ),
                      splashRadius: 18,
                      tooltip: l10n.clearSearch,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
