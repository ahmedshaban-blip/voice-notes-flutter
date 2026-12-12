import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

class SheetAction extends StatelessWidget {
  const SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final tint = color ?? colors.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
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
              child: Icon(icon, size: 18, color: tint),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: detectDirection(
                  label,
                  fallback: Directionality.of(context),
                ),
                style: AppText.metaBase.copyWith(
                  fontSize: AppTypeSize.s14,
                  fontWeight: FontWeight.w500,
                  color: tint,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
