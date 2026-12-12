import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// A tooltip is a petrol plate with the words the key would have said.
TooltipThemeData tooltipTheme(AppColors c) => TooltipThemeData(
      decoration: BoxDecoration(
        color: c.controlFill,
        borderRadius: BorderRadius.circular(Radii.key),
      ),
      textStyle: AppText.metaBase.copyWith(
        fontSize: AppTypeSize.s12,
        color: c.onControl,
      ),
    );
