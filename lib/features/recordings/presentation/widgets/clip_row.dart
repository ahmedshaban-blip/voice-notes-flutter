import 'package:material_ui/material_ui.dart';
import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/round_action.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/tick_rule_painter.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/text_key.dart';

class ClipRow extends StatelessWidget {
  const ClipRow({
    super.key,
    required this.recording,
    required this.index,
    required this.playing,
    required this.position,
    required this.total,
    required this.busy,
    required this.missing,
    required this.showTranscribe,
    required this.note,
    required this.onPlay,
    required this.onTranscribe,
    required this.onDelete,
  });

  final Recording recording;
  final int index;
  final bool playing;
  final Duration position;
  final Duration total;
  final bool busy;
  final bool missing;
  final bool showTranscribe;
  final String? note;
  final VoidCallback onPlay;
  final VoidCallback onTranscribe;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final id = recording.id;
    final progress = total.inMilliseconds <= 0
        ? 0.0
        : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              RoundAction(
                key: ValueKey<String>('clip-play-$id'),
                icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                tooltip: missing
                    ? l10n.missingAudioTooltip
                    : (playing ? l10n.pause : l10n.playTooltip),
                onPressed: missing ? null : onPlay,
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: SizedBox(
                  height: 18,
                  child: CustomPaint(
                    painter: TickRulePainter(
                      progress: progress,
                      line: colors.line2,
                      signal: missing ? colors.ink3 : colors.signal,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              Readout(
                clock(playing ? position : total),
                style: AppText.readout(context).copyWith(color: colors.ink2),
              ),
            ],
          ),
          const SizedBox(height: Space.s4),
          Row(
            children: <Widget>[
              Text(
                recording.isStandalone
                    ? l10n.clipLabelVoice
                    : l10n.clipLabelDictation,
                style: AppText.micro(context).copyWith(color: colors.ink3),
              ),
              const SizedBox(width: Space.s8),
              Flexible(
                child: Text(
                  l10n.clipIndexLine(
                    index,
                    clipStamp(context, recording.created),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.metaBase.copyWith(color: colors.ink2),
                ),
              ),
              const Spacer(),
              if (busy)
                Text(
                  l10n.working,
                  style: AppText.metaBase.copyWith(color: colors.ink3),
                )
              else if (showTranscribe && recording.isStandalone)
                TextKey(
                  key: ValueKey<String>('clip-transcribe-$id'),
                  label: l10n.transcribe,
                  onPressed: onTranscribe,
                )
              else if (!recording.isStandalone)
                Text(
                  l10n.transcribedTag,
                  style: AppText.metaBase.copyWith(color: colors.ink3),
                ),
              const SizedBox(width: Space.s4),
              IconButton(
                key: ValueKey<String>('clip-delete-$id'),
                onPressed: busy ? null : onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: colors.ink3,
                ),
                tooltip: l10n.deleteRecordingTooltip,
                splashRadius: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Space.s4),
              child: Text(
                note!,
                key: ValueKey<String>('clip-note-$id'),
                textDirection: detectDirection(
                  note!,
                  fallback: Directionality.of(context),
                ),
                textAlign: TextAlign.start,
                style: AppText.metaBase.copyWith(
                  height: 1.35,
                  color: missing ? colors.signalInk : colors.ink2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
