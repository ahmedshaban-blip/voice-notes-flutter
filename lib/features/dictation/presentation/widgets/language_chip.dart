import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/recognition_language_label.dart';

/// The recognition-language key: the code in mono on a hairline, because it is
/// a machine setting and reads the same in both languages.
class LanguageChip extends StatelessWidget {
  const LanguageChip({super.key, required this.localeId, required this.onTap});

  final String localeId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final language = RecognitionLanguage.byId(localeId);
    return Semantics(
      button: true,
      label: l10n.languageChipTooltip(language.label(l10n)),
      child: Tooltip(
        message: l10n.languageChipTooltip(language.label(l10n)),
        waitDuration: const Duration(milliseconds: 500),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: Space.s12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.key - 1),
                border: Border.all(color: colors.line2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      language.short,
                      style: AppText.readout(context).copyWith(
                        color: colors.ink2,
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s4),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 15,
                    color: colors.ink3,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
