import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// A heading inside a sheet: muted, sentence case, no rule. The cards under it
/// say where the group starts and stops.
class SheetLabel extends StatelessWidget {
  const SheetLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: Space.s4,
        bottom: Space.s8,
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.metaBase.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colors.ink3,
        ),
      ),
    );
  }
}
