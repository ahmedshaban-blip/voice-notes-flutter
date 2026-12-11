import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

class FilledKey extends StatelessWidget {
  const FilledKey({
    super.key,
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
  });

  final String label;
  final VoidCallback onPressed;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(Radii.key - 1),
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: Space.s16),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppText.metaBase.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}
