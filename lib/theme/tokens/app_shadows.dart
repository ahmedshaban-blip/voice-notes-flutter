import 'package:material_ui/material_ui.dart';

/// The system has no elevation: depth comes from a fill and a hairline, never
/// from a shadow. The list exists so the rule has somewhere to live and so a
/// future component has an obvious place to look before inventing one.
abstract final class Shadows {
  static const List<BoxShadow> none = <BoxShadow>[];

  /// No widget in the app may set a shadow.
  static const double elevation = 0;
}
