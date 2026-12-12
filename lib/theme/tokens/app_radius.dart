/// Corner radii. The card radius is the system's 16; a key is 12; a pill is a
/// stadium, whatever its height.
abstract final class Radii {
  static const double none = 0;
  static const double mark = 2;
  static const double key = 12;
  static const double sheet = 6;
  static const double micKey = 23;

  /// The card, and the brand's card layer.
  static const double card = 16;

  /// Stadium. The search field, the collection chips and the new-note key.
  static const double pill = 999;
}
