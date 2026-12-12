import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/recognition_language_label.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

Future<void> showLanguageSheet(
  BuildContext context, {
  required NotesCubit controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: AppColors.of(context).bg,
    builder: (context) => BlocBuilder<NotesCubit, NotesState>(
      builder: (context, _) {
        final colors = AppColors.of(context);
        final l10n = AppLocalizations.of(context);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.recognitionLanguage,
                  style: AppText.display.copyWith(
                    fontSize: AppTypeSize.s20,
                    color: colors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.languageSheetBody,
                  style: AppText.meta(colors).copyWith(height: 1.5),
                ),
                const SizedBox(height: 10),
                for (final language in RecognitionLanguage.all)
                  InkWell(
                    onTap: () {
                      controller.setLocale(language.id);
                      Navigator.of(context).pop();
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 4,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Row(
                              children: <Widget>[
                                Text(
                                  language.label(l10n),
                                  style: AppText.label(colors).copyWith(
                                    fontSize: AppTypeSize.s14,
                                    fontWeight: FontWeight.w500,
                                    color: colors.ink,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(language.id, style: AppText.meta(colors)),
                              ],
                            ),
                          ),
                          if (controller.settings.localeId == language.id)
                            Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: colors.signalInk,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
