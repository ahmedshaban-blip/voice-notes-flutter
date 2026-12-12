import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The heading over a group of notes: the stretch of time they come from, in
/// muted ink, aligned with the cards. No rule and no capitals: the cards
/// themselves say where one group ends and the next begins, and Arabic has no
/// capitals to shout with.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s20,
        Space.gutter,
        Space.s8,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.metaBase.copyWith(
          fontSize: AppTypeSize.s13,
          fontWeight: FontWeight.w600,
          color: colors.ink3,
        ),
      ),
    );
  }
}
