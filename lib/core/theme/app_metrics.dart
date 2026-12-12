import 'package:material_ui/material_ui.dart';

abstract final class Space {
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s14 = 14;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;

  /// Side margin: 20, not 16.
  static const double gutter = 20;

  /// Minimum hit target.
  static const double touch = 44;
}

abstract final class Radii {
  static const double none = 0;
  static const double mark = 2;
  static const double key = 12;
  static const double sheet = 6;
  static const double micKey = 23;

  /// The system sheet's card radius: 16.
  static const double card = 16;

  /// Stadium. The search field, the collection chips and the new-note key are
  /// pills, not boxes: their ends are half their height, whatever that is.
  static const double pill = 999;
}

abstract final class Motion {
  static const Duration press = Duration(milliseconds: 80);
  static const Duration state = Duration(milliseconds: 140);
  static const Duration enter = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 240);
  static const Duration splash = Duration(milliseconds: 400);
  static const Duration splashOut = Duration(milliseconds: 180);
  static const Duration ledCycle = Duration(seconds: 1);
  static const Duration meter = Duration(milliseconds: 90);

  /// No springs, no bounce.
  static const Cubic curve = Cubic(0.2, 0, 0, 1);
}

/// Builds the ThemeData from the tokens: one accent, no elevation, hairlines.
