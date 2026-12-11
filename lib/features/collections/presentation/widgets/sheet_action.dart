import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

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
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: tint),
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
                  fontSize: 14,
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
