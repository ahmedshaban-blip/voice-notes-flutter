import 'package:material_ui/material_ui.dart';

/// The Quvlox Studio system, light and dark: porcelain canvas, tinted cards on
/// a hairline, one hero gradient per screen, and a solid terracotta key.
///
/// Straight from the system sheet Ahmed sent on 12 Dec:
///
///   light  canvas #F8FAFC · card #FFFFFF, mist #E6F4F1 · hairline #D1E5E0
///          ink #0F172A · muted #475569 · petrol #0F4C5C · jade #16A37F
///          key #E85D3F · track #CBD5E1
///   dark   canvas #081217 · card #0F1E26, raised #132630
///          hairline 8% white · ink #F8FAFC · muted #94A3B8 · track #1E293B
///          key #F07156
///
/// Two numbers the sheet's own contrast rule would fail, kept as written
/// because Ahmed asked for the system exactly as it is (12 Dec, "نفذ كما هو
/// بدون تغيير"):
///
///   white on the key   #FFFFFF on #E85D3F 3.46 · on #F07156 2.92
///   white on the hero  over the petrol end 9.51 · over the jade end 3.19
///
/// The key is the only place the app puts a word under 4.5, and it is the
/// primary action, set at 14.5px w600. If it ever has to clear 4.5 the fix is
/// a deeper fill (#CB4029 reaches 4.88 with white) or the obsidian label on
/// the coral the sheet names (5.16 and 6.49) - both one-line changes.
///
/// Everything else in the sheet is measured and clears its floor:
///
///   light  ink 17.1 canvas · muted #475569 7.2 · ink3 #5A6B7B 5.25 canvas,
///          4.86 mist · coral as text #C63C26 4.92 canvas · card edge 1.25
///          (decorative)
///   dark   ink 18.1 canvas · muted #94A3B8 7.4 · ink3 #7F90A2 5.78 canvas,
///          5.20 card · coral as text #F07156 6.49 canvas · hairline 8% white
///          (decorative)
///
/// The sheet names no third ink step, no control border and no coral for text,
/// so those are derived here and measured against the surface they are drawn
/// on. The hairline is decoration everywhere: nothing may rely on a border
/// alone to say "this is a control", because at 1.25-1.6 it cannot carry that.
/// Every control also has a fill, a label or a mark.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// No fill at all. Named here so a widget never reaches for `Colors`, which
  /// would put a Material colour decision inside a feature file. Every use is
  /// a control that draws its own fill or mark instead of a background.
  static const Color none = Color(0x00000000);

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
    required this.signalInk,
    required this.heroFrom,
    required this.heroTo,
    required this.onHero,
    required this.brand,
    required this.controlFill,
    required this.onControl,
    required this.track,
  });

  final Brightness brightness;

  /// Page background: porcelain in light, obsidian petrol in dark.
  final Color bg;

  /// Card and sheet surface.
  final Color panel;

  /// The tinted surface: the mist card, the raised card in dark, a selected
  /// row, an idle chip.
  final Color panelHi;

  final Color ink;
  final Color ink2;
  final Color ink3;

  /// Hairline.
  final Color line;

  /// Control border.
  final Color line2;

  /// The terracotta key: the one primary action, a live status, a destructive
  /// confirmation. A fill, never a word.
  final Color signal;

  /// What is written on [signal].
  final Color onSignal;

  /// The same coral where it has to be a word or a mark on the page rather
  /// than a fill: an error label, a destructive icon, a missing-file line.
  final Color signalInk;

  /// The hero card's gradient, exactly as the sheet writes it: petrol to jade
  /// in light, jade to petrol in dark.
  final Color heroFrom;
  final Color heroTo;

  /// What is written on the hero card.
  final Color onHero;

  /// The primary brand colour for this mode: petrol in light, jade in dark.
  /// A mark, never a body of text on the page.
  final Color brand;

  /// What a selected control is filled with: petrol in light (white on it
  /// 9.51), jade in dark with the obsidian on it (5.60 - white would be 3.19).
  /// Never ink and never the coral: ink is for words, coral for the one action.
  final Color controlFill;
  final Color onControl;

  /// A progress track, a meter's rail.
  final Color track;

  /// The hero card's fill: the sheet's 135deg brand gradient, one per screen.
  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[heroFrom, heroTo],
      );

  static const light = AppColors(
    brightness: Brightness.light,
    bg: Color(0xFFF8FAFC),
    panel: Color(0xFFFFFFFF),
    panelHi: Color(0xFFE6F4F1),
    ink: Color(0xFF0F172A),
    ink2: Color(0xFF475569),
    ink3: Color(0xFF5A6B7B),
    line: Color(0xFFD1E5E0),
    line2: Color(0xFFB9D2CC),
    signal: Color(0xFFE85D3F),
    onSignal: Color(0xFFFFFFFF),
    signalInk: Color(0xFFC63C26),
    heroFrom: Color(0xFF0F4C5C),
    heroTo: Color(0xFF16A37F),
    onHero: Color(0xFFFFFFFF),
    brand: Color(0xFF0F4C5C),
    controlFill: Color(0xFF0F4C5C),
    onControl: Color(0xFFFFFFFF),
    track: Color(0xFFCBD5E1),
  );

  static const dark = AppColors(
    brightness: Brightness.dark,
    bg: Color(0xFF081217),
    panel: Color(0xFF0F1E26),
    panelHi: Color(0xFF132630),
    ink: Color(0xFFF8FAFC),
    ink2: Color(0xFF94A3B8),
    ink3: Color(0xFF7F90A2),
    line: Color(0x14FFFFFF),
    line2: Color(0x24FFFFFF),
    signal: Color(0xFFF07156),
    onSignal: Color(0xFFFFFFFF),
    signalInk: Color(0xFFF07156),
    heroFrom: Color(0xFF16A37F),
    heroTo: Color(0xFF0F4C5C),
    onHero: Color(0xFFFFFFFF),
    brand: Color(0xFF16A37F),
    controlFill: Color(0xFF16A37F),
    onControl: Color(0xFF0F172A),
    track: Color(0xFF1E293B),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  // --- names the older widgets still use -------------------------------
  Color get paper => bg;
  Color get surface => panel;
  Color get surfaceRaised => panelHi;
  Color get inkMuted => ink2;
  Color get inkFaint => ink3;
  Color get accent => signal;
  Color get accentInk => onSignal;
  Color get accentWash => panelHi;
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
    Color? signalInk,
    Color? heroFrom,
    Color? heroTo,
    Color? onHero,
    Color? brand,
    Color? controlFill,
    Color? onControl,
    Color? track,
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
        signalInk: signalInk ?? this.signalInk,
        heroFrom: heroFrom ?? this.heroFrom,
        heroTo: heroTo ?? this.heroTo,
        onHero: onHero ?? this.onHero,
        brand: brand ?? this.brand,
        controlFill: controlFill ?? this.controlFill,
        onControl: onControl ?? this.onControl,
        track: track ?? this.track,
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
      signalInk: mix(signalInk, other.signalInk),
      heroFrom: mix(heroFrom, other.heroFrom),
      heroTo: mix(heroTo, other.heroTo),
      onHero: mix(onHero, other.onHero),
      brand: mix(brand, other.brand),
      controlFill: mix(controlFill, other.controlFill),
      onControl: mix(onControl, other.onControl),
      track: mix(track, other.track),
    );
  }
}

/// Type. Plex Arabic carries Arabic and Latin, so a mixed note stays in one
/// family. Mono is for machine data only: durations, counts, codes, versions.
