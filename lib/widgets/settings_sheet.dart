import 'package:material_ui/material_ui.dart';

import '../models/recognition_language.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';

/// Appearance, recognition language, and the backup / restore actions.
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
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final isDark = controller.themeMode == ThemeMode.dark ||
            (controller.themeMode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        final colors = isDark ? AppColors.dark : AppColors.light;
        return ColoredBox(
          color: colors.surface,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + navigationInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Settings',
                  style: AppText.headline(colors).copyWith(fontSize: 19),
                ),
                const SizedBox(height: 22),
                _SheetLabel('Appearance'),
                _ThemeSelector(controller: controller),
                const SizedBox(height: 24),
                _SheetLabel('Recognition language'),
                for (final language in RecognitionLanguage.all)
                  _LanguageRow(
                    language: language,
                    selected: controller.settings.localeId == language.id,
                    onTap: () => controller.setLocale(language.id),
                  ),
                const SizedBox(height: 6),
                Text(
                  'Uses the phone’s own speech service. If Egyptian Arabic is not installed on the device, Arabic (MSA) usually is.',
                  style: AppText.meta(colors).copyWith(height: 1.55),
                ),
                const SizedBox(height: 24),
                _SheetLabel('Notes'),
                _ActionRow(
                  icon: Icons.upload_file_rounded,
                  title: 'Back up to a file',
                  subtitle: 'One file with your notes, collections and voice clips (.zip).',
                  onTap: () {
                    Navigator.of(context).pop();
                    onBackup();
                  },
                ),
                _ActionRow(
                  icon: Icons.file_open_rounded,
                  title: 'Restore from a file',
                  subtitle: 'Brings back notes, collections and voice clips. Older JSON backups still work.',
                  onTap: () {
                    Navigator.of(context).pop();
                    onRestore();
                  },
                ),
                const SizedBox(height: 20),
                Container(height: 1, color: colors.line),
                const SizedBox(height: 14),
                Text('Voice Notes 1.0.22 · Flutter', style: AppText.meta(colors)),
                const SizedBox(height: 3),
                Text(
                  'Notes are stored on this phone, inside the app.',
                  style: AppText.meta(colors),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text.toUpperCase(), style: AppText.section(colors)),
    );
  }
}

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.controller});

  final NotesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    const options = <(ThemeMode, String, IconData)>[
      (ThemeMode.system, 'System', Icons.brightness_auto_rounded),
      (ThemeMode.light, 'Light', Icons.light_mode_rounded),
      (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded),
    ];
    final current = controller.themeMode;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: <Widget>[
          for (final option in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => controller.setThemeMode(option.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: current == option.$1
                        ? colors.surfaceRaised
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        option.$3,
                        size: 15,
                        color: current == option.$1
                            ? colors.accent
                            : colors.inkFaint,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        option.$2,
                        style: AppText.label(colors).copyWith(
                          fontWeight: FontWeight.w600,
                          color: current == option.$1
                              ? colors.ink
                              : colors.inkMuted,
                        ),
                      ),
                    ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    language.label,
                    style: AppText.label(colors).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(language.id, style: AppText.meta(colors)),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_rounded, size: 18, color: colors.accent),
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
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.accentWash,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: colors.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: AppText.label(colors).copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.meta(colors)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: colors.inkFaint),
          ],
        ),
      ),
    );
  }
}
