import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';

/// A tooltip is a petrol plate with the words the key would have said.
TooltipThemeData tooltipTheme(AppColors c) => TooltipThemeData(
      decoration: BoxDecoration(
        color: c.controlFill,
        borderRadius: BorderRadius.circular(Radii.key),
      ),
      textStyle: AppText.metaBase.copyWith(
        fontSize: 12,
        color: c.onControl,
      ),
    );
