import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

class LanguageRow extends StatelessWidget {
  const LanguageRow({
    super.key,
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
