import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/language_chip.dart';
import 'package:voicenotesflutter/features/dictation/presentation/widgets/mic_button.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';

/// The strip under the note: the microphone, the language the phone listens
/// for, the word count, and the one line that says what just happened.
class EditorDock extends StatelessWidget {
  const EditorDock({
    super.key,
    required this.listening,
    required this.hearingClip,
    required this.level,
    required this.localeId,
    required this.words,
    required this.status,
    required this.statusIsError,
    required this.direction,
    required this.onToggleDictation,
    required this.onHoldStart,
    required this.onHoldEnd,
    required this.onPickLanguage,
  });

  /// True while the recogniser is open, which is what the mic shows.
  final bool listening;

  /// True while a transcribe is playing a clip out loud.
  final bool hearingClip;

  final ValueNotifier<double> level;
  final String localeId;

  /// "12 words", or empty when there is nothing to count.
  final String words;

  final String? status;
  final bool statusIsError;

  /// The direction of the body, so a status line with no letters of its own
  /// keeps the note's direction.
  final TextDirection direction;

  final VoidCallback onToggleDictation;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;
  final VoidCallback onPickLanguage;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s16,
        Space.s12,
        Space.s16,
        Space.s12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              MicButton(
                listening: listening,
                hearingClip: hearingClip,
                level: level,
                onTap: onToggleDictation,
                onHoldStart: onHoldStart,
                onHoldEnd: onHoldEnd,
              ),
              const SizedBox(width: Space.s12),
              LanguageChip(localeId: localeId, onTap: onPickLanguage),
              const Spacer(),
              if (words.isNotEmpty)
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Readout(
                      words,
                      style: AppText.metaBase.copyWith(color: colors.ink2),
                    ),
                  ),
                ),
            ],
          ),
          AnimatedSize(
            duration: Motion.state,
            alignment: Alignment.topCenter,
            child: status == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: Space.s8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            status!,
                            textDirection: detectDirection(
                              status!,
                              fallback: direction,
                            ),
                            textAlign: TextAlign.start,
                            style: AppText.previewBase.copyWith(
                              fontSize: AppTypeSize.s12_5,
                              height: 1.4,
                              color: statusIsError
                                  ? colors.signal
                                  : colors.ink2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
