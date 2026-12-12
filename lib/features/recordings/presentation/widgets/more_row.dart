import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';

class MoreRow extends StatelessWidget {
  const MoreRow({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: Space.s12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.moreClips(count),
                style: AppText.metaBase.copyWith(color: colors.ink2),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.ink3,
              textDirection: Directionality.of(context),
            ),
          ],
        ),
      ),
    );
  }
}
