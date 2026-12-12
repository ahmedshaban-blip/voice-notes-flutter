import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The heading over a group of cards: muted, sentence case, no rule. The cards
/// under it say where the group starts and stops, so the label never needs one.
///
/// The padding is the caller's, because a sheet sits at the sheet gutter and
/// the notes list sits at the list gutter; everything else about the label is
/// the same in both, which is why it is one widget.
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key, required this.padding});

  final String text;
  final EdgeInsetsDirectional padding;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: padding,
      child: Text(
        text,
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
