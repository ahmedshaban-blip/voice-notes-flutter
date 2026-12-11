import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/app_version.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/features/notes/presentation/controllers/notes_controller.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// Appearance, the language of the app, the language of recognition, and the
/// backup / restore actions.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.controller,
    required this.onBackup,
    required this.onRestore,
  });

  final NotesController controller;
  final VoidCallback onBackup;
  final VoidCallback onRestore;

  static Future<void> show(
    BuildContext context, {
    required NotesController controller,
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
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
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
                _SheetLabel(l10n.settingsAppearance),
                _ThemeSelector(controller: controller),
                const SizedBox(height: Space.s24),
                _SheetLabel(l10n.uiLanguage),
                _UiLanguageSelector(controller: controller),
                const SizedBox(height: Space.s24),
                _SheetLabel(l10n.recognitionLanguage),
                for (final language in RecognitionLanguage.all)
                  _LanguageRow(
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
                _SheetLabel(l10n.settingsNotes),
                _ActionRow(
                  icon: Icons.upload_file_rounded,
                  title: l10n.backupAction,
                  subtitle: l10n.backupSubtitle,
                  onTap: () {
                    Navigator.of(context).pop();
                    onBackup();
                  },
                ),
                _ActionRow(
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

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: Row(
        children: <Widget>[
          Text(text.toUpperCase(), style: AppText.micro(context)),
          const SizedBox(width: Space.s12),
          Expanded(child: Container(height: 1, color: colors.line)),
        ],
      ),
    );
  }
}

/// Three plates; the chosen one is filled with ink, never with the accent.
class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.controller});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final options = <(ThemeMode, String)>[
      (ThemeMode.system, l10n.themeSystem),
      (ThemeMode.light, l10n.themeLight),
      (ThemeMode.dark, l10n.themeDark),
    ];
    final current = controller.themeMode;

    return Container(
      decoration: BoxDecoration(border: Border.all(color: colors.line2)),
      child: Row(
        children: <Widget>[
          for (final option in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => controller.setThemeMode(option.$1),
                child: AnimatedContainer(
                  duration: Motion.state,
                  curve: Motion.curve,
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: current == option.$1
                        ? colors.ink
                        : Colors.transparent,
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

/// The language of the interface itself. It changes the whole app at once,
/// including its direction.
class _UiLanguageSelector extends StatelessWidget {
  const _UiLanguageSelector({required this.controller});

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

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final RecognitionLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                language.label(l10n),
                style: AppText.metaBase.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colors.ink,
                ),
              ),
            ),
            // The chosen one is marked with ink: the accent is reserved.
            Text(
              language.short,
              style: AppText.micro(context).copyWith(
                color: selected ? colors.ink : colors.ink3,
              ),
            ),
            if (selected) ...<Widget>[
              const SizedBox(width: Space.s8),
              Icon(Icons.check_rounded, size: 16, color: colors.ink),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: colors.ink2),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: AppText.metaBase.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: Space.s2),
                  Text(
                    subtitle,
                    style: AppText.metaBase.copyWith(
                      height: 1.45,
                      color: colors.ink3,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.ink3,
              // The chevron points the way the text reads.
              textDirection: Directionality.of(context),
            ),
          ],
        ),
      ),
    );
  }
}
