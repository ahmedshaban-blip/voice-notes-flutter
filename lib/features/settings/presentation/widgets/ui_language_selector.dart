import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/controllers/notes_controller.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// The language of the interface itself. It changes the whole app at once,
/// including its direction.
class UiLanguageSelector extends StatelessWidget {
  const UiLanguageSelector({
    super.key,required this.controller});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final options = <(String, String)>[
      ('system', l10n.uiSystem),
      ('ar', l10n.uiArabic),
      ('en', l10n.uiEnglish),
    ];
    final current = controller.settings.uiLanguageName;

    return Container(
      decoration: BoxDecoration(border: Border.all(color: colors.line2)),
      child: Row(
        children: <Widget>[
          for (final option in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => controller.setUiLanguage(option.$1),
                child: AnimatedContainer(
                  duration: Motion.state,
                  curve: Motion.curve,
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        current == option.$1 ? colors.ink : Colors.transparent,
                    border: BorderDirectional(
                      end: option == options.last
                          ? BorderSide.none
                          : BorderSide(color: colors.line2),
                    ),
                  ),
                  child: Text(
                    option.$2,
                    style: AppText.metaBase.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: current == option.$1 ? colors.bg : colors.ink2,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
