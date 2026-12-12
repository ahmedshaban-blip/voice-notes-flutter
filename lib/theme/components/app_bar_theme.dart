import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// The app has no Material app bar today - its header is a card - but a screen
/// that needs one gets the page's own surface, no elevation, ink for its words
/// and the accent nowhere near it.
AppBarThemeData appBarTheme(AppColors c) => AppBarThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: c.ink,
      elevation: Shadows.elevation,
      centerTitle: false,
      titleTextStyle: AppText.h1.copyWith(color: c.ink),
      iconTheme: IconThemeData(color: c.ink2, size: 20),
    );
