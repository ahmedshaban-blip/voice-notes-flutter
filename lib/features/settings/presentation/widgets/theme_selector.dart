import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/segmented.dart';

/// System, light or dark. The chosen plate is filled with ink, never with the
/// accent.
class ThemeSelector extends StatelessWidget {
  const ThemeSelector({super.key, required this.controller});

  final NotesCubit controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Segmented(
      options: <(String, String)>[
        ('system', l10n.themeSystem),
        ('light', l10n.themeLight),
        ('dark', l10n.themeDark),
      ],
      selected: switch (controller.themeMode) {
        ThemeMode.system => 'system',
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
      },
      onPick: (value) => controller.setThemeMode(switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      }),
    );
  }
}
