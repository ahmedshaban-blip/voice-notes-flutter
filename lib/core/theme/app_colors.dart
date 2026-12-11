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
