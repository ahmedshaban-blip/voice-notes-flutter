import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';

/// The dictation key: one 46px circle in the dock. Idle it is an outline with a
/// mic; while it is listening it is filled with the accent and shows a stop
/// square, which is the only thing on the screen that says "happening now".
class MicButton extends StatelessWidget {
  const MicButton({
    super.key,
    required this.listening,
    this.hearingClip = false,
    required this.level,
    required this.onTap,
    required this.onHoldStart,
    required this.onHoldEnd,
  });

  final bool listening;

  /// True while a transcribe is playing a clip to the recogniser: the dock
  /// must not claim it is hearing the user.
  final bool hearingClip;
  final ValueListenable<double> level;
  final VoidCallback onTap;
  final VoidCallback onHoldStart;
  final VoidCallback onHoldEnd;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final live = listening;

    return Semantics(
      button: true,
      label: hearingClip
          ? l10n.micHearingClip
          : (listening ? l10n.micStop : l10n.micStart),
      hint: l10n.micHint,
      child: GestureDetector(
        key: const ValueKey<String>('dictate'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPressStart: (_) => onHoldStart(),
        onLongPressEnd: (_) => onHoldEnd(),
        child: AnimatedContainer(
          duration: Motion.state,
          curve: Motion.curve,
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: live ? colors.signal : Colors.transparent,
            border: Border.all(color: live ? colors.signal : colors.line2),
          ),
          child: Icon(
            live ? Icons.stop_rounded : Icons.mic_none_rounded,
            size: live ? 18 : 20,
            color: live ? colors.onSignal : colors.ink,
          ),
        ),
      ),
    );
  }
}
