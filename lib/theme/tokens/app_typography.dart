import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens/app_colors.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

abstract final class AppText {
  /// Body and labels. Plex Arabic carries Arabic and Latin, so a note that
  /// mixes the two never changes family mid-sentence - which is the one place
  /// the system sheet's Latin body face would do more harm than good.
  static const family = 'IBMPlexArabic';

  /// Headings, from the system sheet. No Arabic in it: every style that names
  /// it falls back to [family] glyph by glyph.
  static const heading = 'SpaceGrotesk';

  /// Numbers, durations, codes, versions: the sheet's metrics face.
  static const mono = 'JetBrainsMono';

  /// The fallback list that keeps a mixed line whole.
  static const fallback = <String>[family];

  static const TextStyle display = TextStyle(
    fontFamily: AppText.heading,
    fontFamilyFallback: fallback,
    fontSize: AppTypeSize.s32,
    height: 1.19,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
  );

  static const TextStyle h1 = TextStyle(
    fontFamily: AppText.heading,
    fontFamilyFallback: fallback,
    fontSize: AppTypeSize.s20,
    height: 1.30,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
  );

  static const TextStyle title = TextStyle(
    fontFamily: AppText.heading,
    fontFamilyFallback: fallback,
    fontSize: AppTypeSize.s24,
    height: 1.375,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
  );

  static const TextStyle rowTitle = TextStyle(
    fontFamily: AppText.heading,
    fontFamilyFallback: fallback,
    fontSize: AppTypeSize.s15,
    height: 1.466,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle previewBase = TextStyle(
    fontFamily: family,
    fontSize: AppTypeSize.s13_5,
    height: 1.48,
  );

  static const TextStyle metaBase = TextStyle(
    fontFamily: family,
    fontSize: AppTypeSize.s11,
    height: 1.27,
    fontWeight: FontWeight.w500,
  );

  /// Arabic needs more leading than Latin at the same size.
  static TextStyle bodyFor(BuildContext context) => TextStyle(
        fontFamily: family,
        fontSize: AppTypeSize.s16,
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
            fontSize: AppTypeSize.s11,
            height: 1.27,
            fontWeight: FontWeight.w600,
            color: colors.ink3,
          )
        : TextStyle(
            fontFamily: mono,
            fontFamilyFallback: fallback,
            fontSize: AppTypeSize.s10_5,
            height: 1.33,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.9,
            color: colors.ink3,
          );
  }

  static TextStyle readout(BuildContext context) => TextStyle(
        fontFamily: mono,
        fontFamilyFallback: fallback,
        fontSize: AppTypeSize.s11_5,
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
      h1.copyWith(fontSize: AppTypeSize.s19, color: c.ink);
  static TextStyle noteTitle(AppColors c) => rowTitle.copyWith(color: c.ink);
  static TextStyle body(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: AppTypeSize.s16,
        height: 1.85,
        color: c.ink,
      );
  static TextStyle preview(AppColors c) =>
      previewBase.copyWith(color: c.ink2);
  static TextStyle label(AppColors c) => metaBase.copyWith(
        fontSize: AppTypeSize.s12,
        height: 1.4,
        color: c.ink2,
      );
  static TextStyle section(AppColors c) => TextStyle(
        fontFamily: mono,
        fontFamilyFallback: fallback,
        fontSize: AppTypeSize.s10_5,
        height: 1.33,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.9,
        color: c.ink3,
      );
  static TextStyle meta(AppColors c) => metaBase.copyWith(color: c.ink3);
  static TextStyle button(AppColors c) => TextStyle(
        fontFamily: family,
        fontSize: AppTypeSize.s14,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: c.ink,
      );
}
