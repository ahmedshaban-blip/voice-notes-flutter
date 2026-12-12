import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// A key in the delete bar: hairline by default, filled for the one that acts.
class BarKey extends StatelessWidget {
  const BarKey({
    super.key,
    required this.label,
    required this.onPressed,
    this.background,
    this.foreground,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final filled = background != null;
    return Material(
      color: background ?? colors.panel,
      borderRadius: BorderRadius.circular(Radii.key - 1),
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          alignment: Alignment.center,
          decoration: filled
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.key - 1),
                  border: Border.all(color: colors.line),
                ),
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: AppTypeSize.s13,
              fontWeight: FontWeight.w600,
              color: foreground ?? colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
