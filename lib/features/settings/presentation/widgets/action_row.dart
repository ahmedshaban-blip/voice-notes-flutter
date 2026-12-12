import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// One thing the sheet can do, as a card: a mist tile holding its icon, the
/// words, and a chevron that points the way the text reads.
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
    final radius = BorderRadius.circular(Radii.card);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Material(
        color: colors.panel,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.s12,
              Space.s12,
              Space.s12,
              Space.s12,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: colors.line),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.panelHi,
                    borderRadius: BorderRadius.circular(Radii.card - 6),
                  ),
                  child: Icon(icon, size: 18, color: colors.brand),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: AppText.metaBase.copyWith(
                          fontSize: AppTypeSize.s14,
                          fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }
}
