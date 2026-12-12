import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/recognition_language_label.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// One recognition language inside the sheet's language card. The chosen one
/// carries a filled mist plate and a petrol tick; nothing here spends the
/// coral, which is the primary action's alone.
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
      child: Container(
        color: selected ? colors.panelHi : Colors.transparent,
        padding: const EdgeInsets.symmetric(
          vertical: Space.s12,
          horizontal: Space.s12,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                language.label(l10n),
                style: AppText.metaBase.copyWith(
                  fontSize: AppTypeSize.s14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: colors.ink,
                ),
              ),
            ),
            Text(
              language.short,
              style: AppText.micro(context).copyWith(
                color: selected ? colors.ink : colors.ink3,
              ),
            ),
            const SizedBox(width: Space.s8),
            Icon(
              selected ? Icons.check_rounded : Icons.circle_outlined,
              size: 16,
              color: selected ? colors.brand : colors.line2,
            ),
          ],
        ),
      ),
    );
  }
}
