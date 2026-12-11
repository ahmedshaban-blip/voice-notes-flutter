import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/recognition_language.dart';
import '../theme/app_theme.dart';

class LanguageChip extends StatelessWidget {
  const LanguageChip({super.key, required this.localeId, required this.onTap});

  final String localeId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final language = RecognitionLanguage.byId(localeId);
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: l10n.languageChipTooltip(language.label(l10n)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colors.paper,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: colors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  language.short,
                  style: AppText.label(colors).copyWith(
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.expand_more_rounded,
                  size: 15,
                  color: colors.inkFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
