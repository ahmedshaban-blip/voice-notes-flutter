import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';

class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: enabled ? colors.line2 : colors.line,
              ),
            ),
            child: Icon(
              icon,
              size: 16,
              color: enabled ? colors.ink : colors.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

/// A ruler of ticks with the played part filled. The app keeps no amplitude,
/// so a waveform would be a drawing of data that does not exist.
