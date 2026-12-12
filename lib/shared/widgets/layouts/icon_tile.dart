import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';

/// The small mist square that holds an icon in a sheet row: 34 points, an
/// 18-point icon, corners two steps in from the card. Settings' action cards
/// and the collections sheets both draw it, so it lives here.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.panelHi,
        borderRadius: BorderRadius.circular(Radii.card - 6),
      ),
      child: Icon(icon, size: 18, color: color),
    );
  }
}
