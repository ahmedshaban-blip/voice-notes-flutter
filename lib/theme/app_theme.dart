import 'package:material_ui/material_ui.dart';

/// Colour roles for the app: warm paper, deep pine, one terracotta signal.
///
/// Deliberately a small, fixed palette rather than a generated scheme, so the
/// light and dark builds stay in the same visual family.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.paper,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.line,
    required this.accent,
    required this.accentInk,
    required this.accentWash,
    required this.signal,
    required this.signalInk,
    required this.signalWash,
  });

  final Brightness brightness;

  /// Page background: warm, low-contrast paper.
  final Color paper;

  /// Slightly lighter sheet used by the editor pane and cards.
  final Color surface;
  final Color surfaceRaised;

  final Color ink;
  final Color inkMuted;
  final Color inkFaint;

  /// Hairline rules and borders.
  final Color line;

  /// Deep pine: the single brand accent.
  final Color accent;
  final Color accentInk;
  final Color accentWash;

  /// Terracotta: recording state, destructive actions, pinned markers.
  final Color signal;
  final Color signalInk;
  final Color signalWash;

  static const light = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFF3F0E9),
    surface: Color(0xFFFBF9F4),
    surfaceRaised: Color(0xFFFFFFFF),
    ink: Color(0xFF191C1A),
    inkMuted: Color(0xFF5F6660),
    inkFaint: Color(0xFF8B928C),
    line: Color(0xFFE2DCCF),
    accent: Color(0xFF1F5C4D),
    accentInk: Color(0xFFF7F5EF),
    accentWash: Color(0xFFE6EEE8),
    signal: Color(0xFFAE4429),
    signalInk: Color(0xFFFFFFFF),
    signalWash: Color(0xFFF7E8E2),
  );

  static const dark = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF0E1211),
    surface: Color(0xFF151A18),
    surfaceRaised: Color(0xFF1B211F),
    ink: Color(0xFFEDEAE1),
    inkMuted: Color(0xFF9AA39D),
    inkFaint: Color(0xFF6F7A74),
    line: Color(0xFF242C29),
    accent: Color(0xFF7FC9B0),
    accentInk: Color(0xFF08211A),
    accentWash: Color(0xFF17241F),
    signal: Color(0xFFE3805F),
    signalInk: Color(0xFF21100A),
    signalWash: Color(0xFF2A1B16),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? paper,
    Color? surface,
    Color? surfaceRaised,
    Color? ink,
    Color? inkMuted,
    Color? inkFaint,
    Color? line,
    Color? accent,
    Color? accentInk,
    Color? accentWash,
    Color? signal,
    Color? signalInk,
    Color? signalWash,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      inkFaint: inkFaint ?? this.inkFaint,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      accentInk: accentInk ?? this.accentInk,
      accentWash: accentWash ?? this.accentWash,
      signal: signal ?? this.signal,
      signalInk: signalInk ?? this.signalInk,
      signalWash: signalWash ?? this.signalWash,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      paper: mix(paper, other.paper),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      inkFaint: mix(inkFaint, other.inkFaint),
      line: mix(line, other.line),
      accent: mix(accent, other.accent),
      accentInk: mix(accentInk, other.accentInk),
      accentWash: mix(accentWash, other.accentWash),
      signal: mix(signal, other.signal),
      signalInk: mix(signalInk, other.signalInk),
      signalWash: mix(signalWash, other.signalWash),
    );
  }
}

/// Named type roles. IBM Plex Sans Arabic carries both Arabic and Latin, so a
/// single family keeps mixed notes visually consistent.
abstract final class AppText {
  static const family = 'IBMPlexArabic';

  static TextStyle brand(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 19,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: c.ink,
      );

  static TextStyle displayTitle(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 25,
        height: 1.4,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: c.ink,
      );

  static TextStyle headline(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 21,
        height: 1.45,
        fontWeight: FontWeight.w600,
        color: c.ink,
      );

  static TextStyle noteTitle(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 15.5,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: c.ink,
      );

  static TextStyle body(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 16.5,
        height: 1.85,
        fontWeight: FontWeight.w400,
        color: c.ink,
      );

  static TextStyle preview(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 13.5,
        height: 1.6,
        fontWeight: FontWeight.w400,
        color: c.inkMuted,
      );

  static TextStyle label(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: c.inkMuted,
      );

  /// Small caps-ish section labels. Tracking only; Arabic has no case.
  static TextStyle section(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.1,
        color: c.inkFaint,
      );

  static TextStyle meta(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 11.5,
        height: 1.3,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
        color: c.inkFaint,
      );

  static TextStyle button(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: c.ink,
      );
}

abstract final class AppTheme {
  static ThemeData light() => _build(AppColors.light);
  static ThemeData dark() => _build(AppColors.dark);

  static ThemeData _build(AppColors c) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      fontFamily: AppText.family,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: c.ink,
      displayColor: c.ink,
      fontFamily: AppText.family,
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.paper,
      canvasColor: c.paper,
      textTheme: textTheme,
      colorScheme: ColorScheme(
        brightness: c.brightness,
        primary: c.accent,
        onPrimary: c.accentInk,
        primaryContainer: c.accentWash,
        onPrimaryContainer: c.accent,
        secondary: c.signal,
        onSecondary: c.signalInk,
        secondaryContainer: c.signalWash,
        onSecondaryContainer: c.signal,
        error: c.signal,
        onError: c.signalInk,
        surface: c.surface,
        onSurface: c.ink,
        surfaceContainerHighest: c.surfaceRaised,
        onSurfaceVariant: c.inkMuted,
        outline: c.line,
        outlineVariant: c.line,
        shadow: const Color(0x1A000000),
        scrim: const Color(0x66000000),
        inverseSurface: c.ink,
        onInverseSurface: c.paper,
        inversePrimary: c.accentWash,
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: c.inkMuted, size: 20),
      splashFactory: InkSparkle.splashFactory,
      highlightColor: Colors.transparent,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(
          fontFamily: AppText.family,
          fontSize: 14,
          color: c.paper,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titleTextStyle: AppText.headline(c).copyWith(fontSize: 18),
        contentTextStyle: AppText.preview(c).copyWith(fontSize: 14),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.22),
        selectionHandleColor: c.accent,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.ink,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(
          fontFamily: AppText.family,
          fontSize: 12,
          color: c.paper,
        ),
      ),
      extensions: [c],
    );
  }
}
