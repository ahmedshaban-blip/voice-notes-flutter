import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/app_version.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/shared/widgets/layouts/group_label.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/theme_selector.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/ui_language_selector.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/language_row.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/action_row.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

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
      backgroundColor: AppColors.none,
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
          color: colors.bg,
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
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line2,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s20),
                Text(
                  l10n.settings,
                  style: AppText.display.copyWith(
                    fontSize: AppTypeSize.s24,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: Space.s20),
                GroupLabel(
                  l10n.settingsAppearance,
                  padding: const EdgeInsetsDirectional.only(
                    start: Space.s4,
                    bottom: Space.s8,
                  ),
                ),
                ThemeSelector(controller: controller),
                const SizedBox(height: Space.s20),
                GroupLabel(
                  l10n.uiLanguage,
                  padding: const EdgeInsetsDirectional.only(
                    start: Space.s4,
                    bottom: Space.s8,
                  ),
                ),
                UiLanguageSelector(controller: controller),
                const SizedBox(height: Space.s20),
                GroupLabel(
                  l10n.recognitionLanguage,
                  padding: const EdgeInsetsDirectional.only(
                    start: Space.s4,
                    bottom: Space.s8,
                  ),
                ),
                _Card(
                  children: <Widget>[
                    for (final language in RecognitionLanguage.all)
                      LanguageRow(
                        language: language,
                        selected: controller.settings.localeId == language.id,
                        onTap: () => controller.setLocale(language.id),
                      ),
                  ],
                ),
                const SizedBox(height: Space.s12),
                Text(
                  l10n.speechServiceNote,
                  style: AppText.metaBase.copyWith(
                    height: 1.55,
                    color: colors.ink3,
                  ),
                ),
                const SizedBox(height: Space.s20),
                GroupLabel(
                  l10n.settingsNotes,
                  padding: const EdgeInsetsDirectional.only(
                    start: Space.s4,
                    bottom: Space.s8,
                  ),
                ),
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
                const SizedBox(height: Space.s16),
                Text(
                  l10n.settingsVersion(appVersion),
                  style: AppText.metaBase.copyWith(color: colors.ink3),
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

/// A card that holds rows: white on the canvas, 16px, a hairline, and a rule
/// between rows so each one reads as its own line.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Padding(
            padding: const EdgeInsetsDirectional.only(start: Space.s12),
            child: Container(height: 1, color: colors.line),
          ),
        );
      }
      rows.add(children[i]);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: colors.line),
      ),
      child: Column(children: rows),
    );
  }
}
