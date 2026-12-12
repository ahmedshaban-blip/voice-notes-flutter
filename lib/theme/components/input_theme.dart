import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// The caret and the selection: the accent marks where you are typing, and the
/// selection is the same accent at 22%, the one opacity the system allows.
TextSelectionThemeData textSelectionTheme(AppColors c) =>
    TextSelectionThemeData(
      cursorColor: c.signal,
      selectionColor: c.signal.withValues(alpha: 0.22),
      selectionHandleColor: c.signal,
    );
