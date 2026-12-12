import 'package:material_ui/material_ui.dart';

/// Timing. Short, linear or a single ease-out curve: no springs, no bounce.
abstract final class Motion {
  static const Duration press = Duration(milliseconds: 80);
  static const Duration state = Duration(milliseconds: 140);
  static const Duration enter = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 240);
  static const Duration splash = Duration(milliseconds: 400);
  static const Duration splashOut = Duration(milliseconds: 180);
  static const Duration ledCycle = Duration(seconds: 1);
  static const Duration meter = Duration(milliseconds: 90);

  /// The one curve the app eases with.
  static const Cubic curve = Cubic(0.2, 0, 0, 1);
}
