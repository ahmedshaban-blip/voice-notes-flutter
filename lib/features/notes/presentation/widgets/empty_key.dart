import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_theme.dart';

class EmptyKey extends StatelessWidget {
  const EmptyKey({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: Space.touch),
          padding: const EdgeInsets.symmetric(horizontal: Space.s20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.key - 1),
            border: Border.all(color: colors.line2),
          ),
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
