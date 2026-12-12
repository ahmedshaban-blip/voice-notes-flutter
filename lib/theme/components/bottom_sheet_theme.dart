import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// A sheet opens on the page itself, so it takes the canvas colour. The top
/// corners stay at the sheet radius the screens were drawn with; the card
/// radius is a Phase 4 decision, not a side effect of moving a file.
BottomSheetThemeData bottomSheetTheme(AppColors c) => BottomSheetThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
      ),
    );
