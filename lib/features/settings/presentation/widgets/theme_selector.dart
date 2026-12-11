import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/presentation/controllers/notes_controller.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// Three plates; the chosen one is filled with ink, never with the accent.
class ThemeSelector extends StatelessWidget {
  const ThemeSelector({
    super.key,required this.controller});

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
