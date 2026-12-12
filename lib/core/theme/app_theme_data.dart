import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/theme/app_colors.dart';
import 'package:voicenotesflutter/core/theme/app_metrics.dart';
import 'package:voicenotesflutter/core/theme/app_text.dart';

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
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.ink2, size: 20),
    textTheme: base.textTheme.apply(
      bodyColor: c.ink,
      displayColor: c.ink,
      fontFamily: AppText.family,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.panel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.sheet)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.panel,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.signal,
      selectionColor: c.signal.withValues(alpha: 0.22),
      selectionHandleColor: c.signal,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: c.controlFill,
        borderRadius: BorderRadius.circular(Radii.key),
      ),
      textStyle: TextStyle(
        fontFamily: AppText.family,
        fontSize: 12,
        color: c.onControl,
      ),
    ),
    colorScheme: ColorScheme(
      brightness: c.brightness,
      primary: c.signal,
      onPrimary: c.onSignal,
      secondary: c.ink,
      onSecondary: c.bg,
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

/// Kept for the widgets that still call AppTheme.light() / AppTheme.dark().
abstract final class AppTheme {
  static ThemeData light() => buildTheme(AppColors.light);
  static ThemeData dark() => buildTheme(AppColors.dark);
}
