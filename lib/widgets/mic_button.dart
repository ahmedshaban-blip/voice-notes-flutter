import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';

/// The dictation control. Tap to start and tap again to stop, or hold it while
/// speaking. While listening it turns terracotta and shows a level meter.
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
    final background = listening ? colors.signal : colors.accent;
    final foreground = listening ? colors.signalInk : colors.accentInk;

    return Semantics(
      button: true,
      label: hearingClip
          ? l10n.micHearingClip
          : (listening ? l10n.micStop : l10n.micStart),
      hint: l10n.micHint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPressStart: (_) => onHoldStart(),
        onLongPressEnd: (_) => onHoldEnd(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(22),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: background.withValues(alpha: 0.20),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                size: 18,
                color: foreground,
              ),
              const SizedBox(width: 8),
              Text(
                listening
                    ? (hearingClip
                        ? l10n.micLabelHearing
                        : l10n.micLabelListening)
                    : l10n.micLabelIdle,
                style: AppText.button(colors).copyWith(
                  color: foreground,
                  fontSize: 14,
                ),
              ),
              if (listening) ...<Widget>[
                const SizedBox(width: 10),
                _LevelMeter(level: level, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.level, required this.color});

  final ValueListenable<double> level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: level,
      builder: (context, value, _) {
        final normalized = (!value.isFinite ? 0.0 : value.clamp(0.0, 12.0)) / 12.0;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var index = 0; index < 4; index++)
              Padding(
                padding: const EdgeInsets.only(right: 2.5),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  width: 2.5,
                  height: 4 + normalized * (7 + index * 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
