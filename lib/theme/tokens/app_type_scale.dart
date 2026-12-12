/// The type scale, in points.
///
/// One file owns the sizes the app draws with, so a widget cannot invent one
/// and a later pass can see every site before changing a step. The steps are
/// named by their point size because that is all they are: this records the
/// scale the design already uses, it does not redesign it. Sizes live here;
/// family, weight and colour stay with the styles in [AppText].
abstract final class AppTypeSize {
  static const double s10_5 = 10.5;
  static const double s11 = 11;
  static const double s11_5 = 11.5;
  static const double s12 = 12;
  static const double s12_5 = 12.5;
  static const double s13 = 13;
  static const double s13_5 = 13.5;
  static const double s14 = 14;
  static const double s14_5 = 14.5;
  static const double s15 = 15;
  static const double s16 = 16;
  static const double s19 = 19;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s29 = 29;
  static const double s32 = 32;
}
