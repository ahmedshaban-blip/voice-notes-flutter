import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_theme.dart';

/// A square key: a mist tile with a hairline, 12px corners, no ripple.
/// Pressing it moves it down a pixel and deepens the fill, which is the only
/// depth in the system. A key that sits on a gradient passes its own fill.
class AppIconButton extends StatefulWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.filled = false,
    this.size = 19,
    this.side = 33,
    this.background,
    this.radius,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  /// The primary key of a header (the "+"): a filled surface, still a square.
  final bool filled;
  final double size;

  /// The key's square side. The list header uses 33, the editor 38.
  final double side;

  /// A fill of its own, for a key that sits on the page rather than in a bar.
  final Color? background;

  /// Corner radius. Defaults to the 3px key.
  final double? radius;

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.onPressed != null;
    final foreground = enabled
        ? (widget.color ?? (widget.filled ? colors.ink : colors.ink2))
        : colors.ink3;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        waitDuration: const Duration(milliseconds: 600),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: enabled ? () => setState(() => _down = false) : null,
          onTapUp: enabled
              ? (_) {
                  setState(() => _down = false);
                  widget.onPressed?.call();
                }
              : null,
          child: AnimatedContainer(
            duration: Motion.press,
            curve: Curves.linear,
            transform: Matrix4.translationValues(0, _down ? 1 : 0, 0),
            width: widget.side,
            height: widget.side,
            decoration: BoxDecoration(
              color: _down
                  ? colors.line
                  : (widget.background ??
                      (widget.filled ? colors.panelHi : colors.panelHi)),
              borderRadius: BorderRadius.circular(widget.radius ?? 12),
              border: Border.all(color: colors.line2),
            ),
            child: Icon(widget.icon, size: widget.size, color: foreground),
          ),
        ),
      ),
    );
  }
}
