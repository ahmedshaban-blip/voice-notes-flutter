import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// A small heading over a group of notes, with a hairline running to the edge.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.gutter,
        Space.s16,
        Space.gutter,
        Space.s8,
      ),
      child: Row(
        children: <Widget>[
          Text(label.toUpperCase(), style: AppText.micro(context)),
          const SizedBox(width: Space.s12),
          Expanded(child: Container(height: 1, color: colors.line)),
        ],
      ),
    );
  }
}
