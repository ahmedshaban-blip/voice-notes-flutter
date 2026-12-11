// Instrument — design tokens for Voice Notes.
//
// One accent (teal), one family (Plex Arabic) plus a mono for machine data,
// hairline rules instead of cards, no elevation, no blur, no gradients.
// No widget may depend on a colour or a size that is not declared here.
import 'package:material_ui/material_ui.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.bg,
    required this.panel,
    required this.panelHi,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.line,
    required this.line2,
    required this.signal,
    required this.onSignal,
  });

  final Brightness brightness;

  /// Page background.
  final Color bg;

  /// Editor and sheet surface.
  final Color panel;

  /// The selected row.
  final Color panelHi;

  final Color ink;
  final Color ink2;
  final Color ink3;

  /// Hairline.
  final Color line;

  /// Control border.
  final Color line2;

  /// The single accent: live capture, the current position, a destructive
  /// confirmation, and an error that needs the user. Nothing else.
  final Color signal;
  final Color onSignal;

  /// Teal accent (Ahmed's pick, Dec 11 2026): #176A61 light, #5AD9C8 dark.
  static const light = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFE8E5DD),
    panel: Color(0xFFF1EFE8),
    panelHi: Color(0xFFFAF9F5),
    ink: Color(0xFF191A17),
    ink2: Color(0xFF4E5048),
    ink3: Color(0xFF66685E),
    line: Color(0xFFCFCCC1),
    line2: Color(0xFFB4B1A4),
    signal: Color(0xFF176A61),
    onSignal: Color(0xFFFFF7F3),
  );

  static const dark = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF0F1010),
    panel: Color(0xFF161716),
    panelHi: Color(0xFF1F201D),
    ink: Color(0xFFEAE7DD),
    ink2: Color(0xFF9C9D94),
    ink3: Color(0xFF7E8076),
    line: Color(0xFF2B2C28),
    line2: Color(0xFF3D3E37),
    signal: Color(0xFF5AD9C8),
    onSignal: Color(0xFF062420),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  // --- names the older widgets still use -------------------------------
  // Kept so the editor, the settings sheet and the audio panel compile and
  // pick up the new palette without being rewritten in this phase.
  Color get paper => bg;
  Color get surface => panel;
  Color get surfaceRaised => panelHi;
  Color get inkMuted => ink2;
  Color get inkFaint => ink3;
  Color get accent => signal;
  Color get accentInk => onSignal;
  Color get accentWash => panelHi;
  Color get signalInk => onSignal;
  Color get signalWash => panelHi;

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? bg,
    Color? panel,
    Color? panelHi,
    Color? ink,
    Color? ink2,
    Color? ink3,
    Color? line,
    Color? line2,
    Color? signal,
    Color? onSignal,
  }) =>
      AppColors(
        brightness: brightness ?? this.brightness,
        bg: bg ?? this.bg,
        panel: panel ?? this.panel,
        panelHi: panelHi ?? this.panelHi,
        ink: ink ?? this.ink,
        ink2: ink2 ?? this.ink2,
        ink3: ink3 ?? this.ink3,
        line: line ?? this.line,
        line2: line2 ?? this.line2,
        signal: signal ?? this.signal,
        onSignal: onSignal ?? this.onSignal,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: mix(bg, other.bg),
      panel: mix(panel, other.panel),
      panelHi: mix(panelHi, other.panelHi),
      ink: mix(ink, other.ink),
      ink2: mix(ink2, other.ink2),
      ink3: mix(ink3, other.ink3),
      line: mix(line, other.line),
      line2: mix(line2, other.line2),
      signal: mix(signal, other.signal),
      onSignal: mix(onSignal, other.onSignal),
    );
  }
}

/// Type. Plex Arabic carries Arabic and Latin, so a mixed note stays in one
/// family. Mono is for machine data only: durations, counts, codes, versions.
abstract final class AppText {
  static const family = 'IBMPlexArabic';
  static const mono = 'IBMPlexMono';

  static const TextStyle display = TextStyle(
    fontFamily: family,
    fontSize: 32,
    height: 1.19,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: family,
    fontSize: 20,
    height: 1.30,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  static const TextStyle title = TextStyle(
    fontFamily: family,
    fontSize: 24,
    height: 1.375,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static const TextStyle rowTitle = TextStyle(
    fontFamily: family,
    fontSize: 15,
    height: 1.466,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle previewBase = TextStyle(
    fontFamily: family,
    fontSize: 13.5,
    height: 1.48,
  );

  static const TextStyle metaBase = TextStyle(
    fontFamily: family,
    fontSize: 11,
    height: 1.27,
    fontWeight: FontWeight.w500,
  );

  /// Arabic needs more leading than Latin at the same size.
  static TextStyle bodyFor(BuildContext context) => TextStyle(
        fontFamily: family,
        fontSize: 16,
        height: Directionality.of(context) == TextDirection.rtl ? 1.81 : 1.625,
        color: AppColors.of(context).ink,
      );

  static TextStyle previewFor(BuildContext context) =>
      previewBase.copyWith(color: AppColors.of(context).ink2);

  static TextStyle metaFor(BuildContext context) =>
      metaBase.copyWith(color: AppColors.of(context).ink3);

  /// Latin micro-label: tracked. Arabic must never be tracked (it breaks the
  /// joining), so an RTL label gets the Plex Arabic face with no tracking.
  static TextStyle micro(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final colors = AppColors.of(context);
    return rtl
        ? TextStyle(
            fontFamily: family,
            fontSize: 11,
            height: 1.27,
            fontWeight: FontWeight.w600,
            color: colors.ink3,
          )
        : TextStyle(
            fontFamily: mono,
            fontSize: 10.5,
            height: 1.33,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.9,
            color: colors.ink3,
          );
  }

  static TextStyle readout(BuildContext context) => TextStyle(
        fontFamily: mono,
        fontSize: 11.5,
        height: 1.22,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.3,
        color: AppColors.of(context).ink,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      );

  // --- names the older widgets still use -------------------------------
  static TextStyle brand(AppColors c) => h1.copyWith(color: c.ink);
  static TextStyle displayTitle(AppColors c) => title.copyWith(color: c.ink);
  static TextStyle headline(AppColors c) =>
      h1.copyWith(fontSize: 19, color: c.ink);
  static TextStyle noteTitle(AppColors c) => rowTitle.copyWith(color: c.ink);
  static TextStyle body(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 16,
        height: 1.85,
        color: c.ink,
      );
  static TextStyle preview(AppColors c) =>
      previewBase.copyWith(color: c.ink2);
  static TextStyle label(AppColors c) => metaBase.copyWith(
        fontSize: 12,
        height: 1.4,
        color: c.ink2,
      );
  static TextStyle section(AppColors c) => TextStyle(
        fontFamily: mono,
        fontSize: 10.5,
        height: 1.33,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.9,
        color: c.ink3,
      );
  static TextStyle meta(AppColors c) => metaBase.copyWith(color: c.ink3);
  static TextStyle button(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: c.ink,
      );
}

abstract final class Space {
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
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
  static const double key = 4;
  static const double sheet = 6;
  static const double micKey = 23;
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
        color: c.ink,
        borderRadius: BorderRadius.circular(Radii.key),
      ),
      textStyle: TextStyle(
        fontFamily: AppText.family,
        fontSize: 12,
        color: c.bg,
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
