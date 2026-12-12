import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/tokens.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// Material's own buttons, mapped onto the palette. The app draws its keys by
/// hand (the coral pill, the petrol plates, the mist tiles); these exist for the
/// dialogs and for anything that asks Flutter for a button.
ButtonThemeData buttonTheme(AppColors c) => ButtonThemeData(
      textTheme: ButtonTextTheme.normal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.key),
      ),
    );

TextButtonThemeData textButtonTheme(AppColors c) => TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.ink2,
        textStyle: AppText.metaBase.copyWith(
          fontSize: AppTypeSize.s13_5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.key),
        ),
      ),
    );

FilledButtonThemeData filledButtonTheme(AppColors c) => FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.signal,
        foregroundColor: c.onSignal,
        elevation: Shadows.elevation,
        textStyle: AppText.metaBase.copyWith(
          fontSize: AppTypeSize.s13_5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.key),
        ),
      ),
    );
