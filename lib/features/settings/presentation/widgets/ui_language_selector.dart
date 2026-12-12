import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/segmented.dart';

/// The language of the interface itself. It changes the whole app at once,
/// including its direction.
class UiLanguageSelector extends StatelessWidget {
  const UiLanguageSelector({super.key, required this.controller});

  final NotesCubit controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Segmented(
      options: <(String, String)>[
        ('system', l10n.uiSystem),
        ('ar', l10n.uiArabic),
        ('en', l10n.uiEnglish),
      ],
      selected: controller.settings.uiLanguageName,
      onPick: controller.setUiLanguage,
    );
  }
}
