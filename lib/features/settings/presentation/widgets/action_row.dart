import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

class ActionRow extends StatelessWidget {
  const ActionRow({
    super.key,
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
