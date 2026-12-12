import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// Cards carry no elevation: a fill and a hairline, nothing else.
CardThemeData cardTheme(AppColors c) => CardThemeData(
      color: c.panel,
      surfaceTintColor: Colors.transparent,
      elevation: Shadows.elevation,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: BorderSide(color: c.line),
      ),
    );

/// The hairline, at the one weight the system draws.
DividerThemeData dividerTheme(AppColors c) =>
    DividerThemeData(color: c.line, thickness: 1, space: 1);
