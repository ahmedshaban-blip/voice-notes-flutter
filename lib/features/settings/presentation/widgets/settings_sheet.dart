import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/app_version.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/sheet_label.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/theme_selector.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/ui_language_selector.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/language_row.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/action_row.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';

/// Appearance, the language of the app, the language of recognition, and the
/// backup / restore actions.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.controller,
    required this.onBackup,
    required this.onRestore,
  });

  final NotesCubit controller;
  final VoidCallback onBackup;
  final VoidCallback onRestore;

  static Future<void> show(
    BuildContext context, {
    required NotesCubit controller,
    required VoidCallback onBackup,
    required VoidCallback onRestore,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SettingsSheet(
        controller: controller,
        onBackup: onBackup,
        onRestore: onRestore,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The sheet's background runs to the bottom edge, but its content has to
    // stop above the system navigation bar: the gesture pill or the three
    // buttons sit on top of whatever is drawn underneath them.
    final navigationInset = MediaQuery.viewPaddingOf(context).bottom;
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<NotesCubit, NotesState>(
      builder: (context, state) {
        final colors = AppColors.of(context);
        return ColoredBox(
          color: colors.panel,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              Space.gutter,
              Space.s12,
              Space.gutter,
              Space.s20 + navigationInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Container(width: 32, height: 2, color: colors.line2),
                ),
                const SizedBox(height: Space.s20),
                Text(
                  l10n.settings,
                  style: AppText.h1.copyWith(fontSize: 19, color: colors.ink),
                ),
                const SizedBox(height: Space.s24),
                SheetLabel(l10n.settingsAppearance),
                ThemeSelector(controller: controller),
                const SizedBox(height: Space.s24),
                SheetLabel(l10n.uiLanguage),
                UiLanguageSelector(controller: controller),
                const SizedBox(height: Space.s24),
                SheetLabel(l10n.recognitionLanguage),
                for (final language in RecognitionLanguage.all)
                  LanguageRow(
                    language: language,
                    selected: controller.settings.localeId == language.id,
                    onTap: () => controller.setLocale(language.id),
                  ),
                const SizedBox(height: Space.s4),
                Text(
                  l10n.speechServiceNote,
                  style: AppText.metaBase.copyWith(
                    height: 1.55,
                    color: colors.ink3,
                  ),
                ),
                const SizedBox(height: Space.s24),
                SheetLabel(l10n.settingsNotes),
                ActionRow(
                  icon: Icons.upload_file_rounded,
                  title: l10n.backupAction,
                  subtitle: l10n.backupSubtitle,
                  onTap: () {
                    Navigator.of(context).pop();
                    onBackup();
                  },
                ),
                ActionRow(
                  icon: Icons.file_open_rounded,
                  title: l10n.restoreAction,
                  subtitle: l10n.restoreSubtitle,
                  onTap: () {
                    Navigator.of(context).pop();
                    onRestore();
                  },
                ),
                const SizedBox(height: Space.s20),
                Container(height: 1, color: colors.line),
                const SizedBox(height: Space.s12),
                Row(
                  children: <Widget>[
                    Text(
                      l10n.settingsVersion(appVersion),
                      style: AppText.metaBase.copyWith(color: colors.ink3),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s4),
                Text(
                  l10n.settingsStorage,
                  style: AppText.metaBase.copyWith(color: colors.ink3),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}





