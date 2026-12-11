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

  /// Quvlox Studio palette (Ahmed's brand kit, Dec 12 2026).
  ///
  /// Straight from the kit: accent #0E7C7B, canvas #FAFAF8 / #16181A, cards
  /// #FFFFFF / #1E2124, ink #1A1D1F, text on dark #F2F2F0, support grey
  /// #8A9199, hairlines #E8E6E1 / #2A2E33, light control border #DDDAD3.
  ///
  /// The kit names no step for a third ink, for the dark control border, or for
  /// a selected row, so those are derived here and measured, WCAG ratio against
  /// the surface the colour is drawn on (4.5 is the floor for text under 18px):
  ///
  ///   light  ink 16.9 white · ink2 7.6 white · ink3 4.9 white, 4.7 canvas
  ///          white on accent 5.0 · accent on canvas 4.8
  ///   dark   ink 15.9 canvas · ink2 5.6 canvas · ink3 5.1 canvas, 4.6 card
  ///          white on accent 5.0 · accent on canvas 3.6 (component colour, not
  ///          text: it fills the live key and marks the open note)
  ///
  /// The accent stays near a tenth of a screen: buttons, the live capture, the
  /// current position, and nothing else.
  ///
  /// The home list fills two surfaces with these and nothing else. A pill or a
  /// key that has to read as filled takes [ink] as its fill and [bg] as its
  /// words, 16.2 light and 15.9 dark, rather than spending the accent on a
  /// large area. A card is [panel] on [bg] with a [line] edge; its title is
  /// [ink], its preview [ink2] (7.6 on a card in light, 5.1 in dark) and its
  /// date [ink3] (4.9 / 4.6). Nothing in the list sits below 4.5.
  static const light = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFFAFAF8),
    panel: Color(0xFFFFFFFF),
    panelHi: Color(0xFFEBF2F2),
    ink: Color(0xFF1A1D1F),
    ink2: Color(0xFF4E555C),
    ink3: Color(0xFF6A7178),
    line: Color(0xFFE8E6E1),
    line2: Color(0xFFDDDAD3),
    signal: Color(0xFF0E7C7B),
    onSignal: Color(0xFFFFFFFF),
  );

  /// Hairlines and borders are decorative here: the kit's #E8E6E1 and #DDDAD3
  /// sit at 1.3 and 1.4 against white, well under the 3:1 a control boundary
  /// would need, so nothing may rely on a border alone to say "this is a
  /// control". Every control also carries a fill, a label or an accent mark.
  static const dark = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF16181A),
    panel: Color(0xFF1E2124),
    panelHi: Color(0xFF1B3134),
    ink: Color(0xFFF2F2F0),
    ink2: Color(0xFF8A9199),
    ink3: Color(0xFF828A91),
    line: Color(0xFF2A2E33),
    line2: Color(0xFF3A4046),
    signal: Color(0xFF0E7C7B),
    onSignal: Color(0xFFFFFFFF),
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
