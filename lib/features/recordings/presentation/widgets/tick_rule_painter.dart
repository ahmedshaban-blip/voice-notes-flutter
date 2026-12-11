import 'package:material_ui/material_ui.dart';

class TickRulePainter extends CustomPainter {
  const TickRulePainter({
    required this.progress,
    required this.line,
    required this.signal,
  });

  final double progress;
  final Color line;
  final Color signal;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 4.0;
    final count = (size.width / spacing).floor();
    if (count <= 0) return;
    final played = (count * progress).round();
    final paint = Paint()..strokeWidth = 1;
    for (var i = 0; i < count; i++) {
      final x = i * spacing + 0.5;
      final tall = i % 4 == 0;
      final height = tall ? size.height : size.height * 0.6;
      paint.color = i < played ? signal : line;
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(TickRulePainter old) =>
      old.progress != progress || old.line != line || old.signal != signal;
}
