import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// A dialog is a card on the page: the card surface, no tint, the card radius.
DialogThemeData dialogTheme(AppColors c) => DialogThemeData(
      backgroundColor: c.panel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.card)),
      ),
    );
