import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/components/app_bar_theme.dart';
import 'package:voicenotesflutter/theme/components/bottom_sheet_theme.dart';
import 'package:voicenotesflutter/theme/components/button_theme.dart';
import 'package:voicenotesflutter/theme/components/card_theme.dart';
import 'package:voicenotesflutter/theme/components/dialog_theme.dart';
import 'package:voicenotesflutter/theme/components/input_theme.dart';
import 'package:voicenotesflutter/theme/components/tooltip_theme.dart';
import 'package:voicenotesflutter/theme/tokens.dart';

export 'package:voicenotesflutter/theme/tokens.dart';

/// The one place a [ThemeData] is assembled. Everything it puts in comes from a
/// token or a component theme: no value is written here.
ThemeData buildTheme(AppColors c) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: c.brightness,
    fontFamily: AppText.family,
    // Press is a 1px shift and a fill, never a ripple.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerTheme: dividerTheme(c),
    cardTheme: cardTheme(c),
    appBarTheme: appBarTheme(c),
    buttonTheme: buttonTheme(c),
    textButtonTheme: textButtonTheme(c),
    filledButtonTheme: filledButtonTheme(c),
    iconTheme: IconThemeData(color: c.ink2, size: 20),
    textTheme: base.textTheme.apply(
      bodyColor: c.ink,
      displayColor: c.ink,
      fontFamily: AppText.family,
    ),
    dialogTheme: dialogTheme(c),
    bottomSheetTheme: bottomSheetTheme(c),
    textSelectionTheme: textSelectionTheme(c),
    tooltipTheme: tooltipTheme(c),
    colorScheme: ColorScheme(
      brightness: c.brightness,
      primary: c.signal,
      onPrimary: c.onSignal,
      secondary: c.controlFill,
      onSecondary: c.onControl,
      surface: c.panel,
      onSurface: c.ink,
      error: c.signal,
      onError: c.onSignal,
      outline: c.line2,
      outlineVariant: c.line,
    ),
    extensions: <ThemeExtension<dynamic>>[c],
  );
}
