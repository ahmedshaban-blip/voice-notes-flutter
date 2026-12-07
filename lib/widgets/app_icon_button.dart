import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Square icon action used in the headers. [filled] gives the primary "+".
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.filled = false,
    this.size = 19,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final bool filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final side = filled ? 38.0 : 40.0;
    final foreground = filled
        ? colors.accentInk
        : (color ?? colors.inkMuted);

    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: filled ? colors.accent : Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: side,
            height: side,
            child: Icon(icon, size: filled ? 20 : size, color: foreground),
          ),
        ),
      ),
    );
  }
}
