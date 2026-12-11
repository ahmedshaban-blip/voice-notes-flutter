import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/core/utils/text_utils.dart';

/// The clips deck: everything audio for the open note, sitting on the page
/// colour between the note and the dock.
///
/// A readout counts the clips, one key records, and each row is a machine
/// reading: a play key, a tick rule, the duration, then which clip it is and
/// what can be done with it. A phone at 360x800 fits three rows; from the
/// fourth, two rows plus "N more" open the rest in a sheet.
class RecordingsPanel extends StatelessWidget {
  const RecordingsPanel({
    super.key,
    required this.recordings,
    required this.recording,
    required this.elapsed,
    required this.playingId,
    required this.loadedId,
    required this.position,
    required this.total,
    required this.busyId,
    required this.onRecord,
    required this.onStopRecording,
    required this.onPlay,
    required this.onTranscribe,
    required this.onDelete,
    this.notes = const <String, String>{},
    this.missing = const <String>{},
    this.hint,
    this.canTranscribe = true,
  });

  /// Newest first, as the controller hands them over.
  final List<Recording> recordings;

  /// True while a voice clip is being captured.
  final bool recording;
  final Duration elapsed;

  /// The recording the player is playing, and the one loaded into it.
  final String? playingId;
  final String? loadedId;
  final Duration position;
  final Duration total;

  /// The row whose action is running: only that row waits, and only while its
  /// own action is running.
  final String? busyId;

  /// What a row should say about itself: why it could not play, what it is
  /// doing, why it stopped.
  final Map<String, String> notes;

  /// Recordings whose audio is no longer on this phone.
  final Set<String> missing;

  final VoidCallback? onRecord;
  final VoidCallback? onStopRecording;
  final void Function(Recording recording) onPlay;
  final void Function(Recording recording) onTranscribe;
  final void Function(Recording recording) onDelete;

  /// One short line about how transcribing works on this phone.
  final String? hint;

  /// Whether this phone can read a recording at all. A phone that cannot gets
  /// no Transcribe key, only the line in [hint] saying why.
  final bool canTranscribe;

  /// Three rows is the most a 360x800 screen holds above the dock.
  static const int _maxRows = 3;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final count = recordings.length;
    final busy = busyId != null;
    final overflowing = count > _maxRows;
    final shown = overflowing
        ? recordings.take(_maxRows - 1).toList(growable: false)
        : recordings;

    return Container(
      decoration: BoxDecoration(
        color: colors.bg,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.s12,
        Space.s12,
        Space.s12,
        Space.s12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Readout(
                l10n.clipsReadout(count),
                style: AppText.micro(context).copyWith(color: colors.ink2),
              ),
              const Spacer(),
              _RecordKey(
                recording: recording,
                elapsed: elapsed,
                enabled: !busy,
                onTap: recording ? onStopRecording : onRecord,
              ),
            ],
          ),
          for (var index = 0; index < shown.length; index++)
            _ClipRow(
              recording: shown[index],
              index: index + 1,
              playing: loadedId == shown[index].id &&
                  playingId == shown[index].id,
              position: loadedId == shown[index].id ? position : Duration.zero,
              total: loadedId == shown[index].id && total > Duration.zero
                  ? total
                  : Duration(milliseconds: shown[index].durationMs),
              busy: busyId == shown[index].id,
              missing: missing.contains(shown[index].id),
              showTranscribe: canTranscribe,
              note: notes[shown[index].id],
              onPlay: () => onPlay(shown[index]),
              onTranscribe: () => onTranscribe(shown[index]),
              onDelete: () => onDelete(shown[index]),
            ),
          if (overflowing)
            _MoreRow(
              count: count - (shown.length),
              onTap: () => _showAll(context),
            ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.s8),
              child: Text(
                hint!,
                style: AppText.metaBase.copyWith(
                  height: 1.45,
                  color: colors.ink3,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAll(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.of(context).panel,
      builder: (sheetContext) {
        final colors = AppColors.of(sheetContext);
        final l10n = AppLocalizations.of(sheetContext);
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              Space.gutter,
              Space.s12,
              Space.gutter,
              Space.s16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(width: 32, height: 2, color: colors.line2),
                ),
                const SizedBox(height: Space.s16),
                Text(
                  l10n.clipsSheetTitle(recordings.length),
                  style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
                ),
                const SizedBox(height: Space.s8),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (var index = 0; index < recordings.length; index++)
                          _ClipRow(
                            recording: recordings[index],
                            index: index + 1,
                            playing: loadedId == recordings[index].id &&
                                playingId == recordings[index].id,
                            position: loadedId == recordings[index].id
                                ? position
                                : Duration.zero,
                            total: loadedId == recordings[index].id &&
                                    total > Duration.zero
                                ? total
                                : Duration(
                                    milliseconds:
                                        recordings[index].durationMs,
                                  ),
                            busy: busyId == recordings[index].id,
                            missing: missing.contains(recordings[index].id),
                            showTranscribe: canTranscribe,
                            note: notes[recordings[index].id],
                            onPlay: () => onPlay(recordings[index]),
                            onTranscribe: () =>
                                onTranscribe(recordings[index]),
                            onDelete: () => onDelete(recordings[index]),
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
    );
  }
}

/// The record key: a hairline and an LED when it is idle, filled with the
/// accent and a stop square while it runs. The label says which state it is in.
class _RecordKey extends StatelessWidget {
  const _RecordKey({
    required this.recording,
    required this.elapsed,
    required this.enabled,
    required this.onTap,
  });

  final bool recording;
  final Duration elapsed;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    final foreground = recording ? colors.onSignal : colors.ink2;

    return Semantics(
      button: true,
      enabled: enabled,
      label: recording ? l10n.panelStop : l10n.panelRecord,
      child: Material(
        color: recording ? colors.signal : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.key - 1),
        child: InkWell(
          key: const ValueKey<String>('clip-record'),
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            decoration: recording
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(Radii.key - 1),
                    border: Border.all(color: colors.line2),
                  ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (recording)
                  Container(
                    width: 9,
                    height: 9,
                    color: colors.onSignal,
                  )
                else
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.line2,
                    ),
                  ),
                const SizedBox(width: Space.s8),
                Text(
                  recording ? l10n.panelStop : l10n.panelRecord,
                  style: AppText.metaBase.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                if (recording) ...<Widget>[
                  const SizedBox(width: Space.s8),
                  Readout(
                    clock(elapsed),
                    style: AppText.readout(context).copyWith(
                      color: colors.onSignal,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One clip: a play key, the rule, the length, then what it is and what can be
/// done with it.
class _ClipRow extends StatelessWidget {
  const _ClipRow({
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
              _RoundAction(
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
                    painter: _TickRulePainter(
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
                  l10n.clipIndexLine(index, clipStamp(context, recording.created)),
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
                _TextKey(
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
                  color: missing ? colors.signal : colors.ink2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: Space.s12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.moreClips(count),
                style: AppText.metaBase.copyWith(color: colors.ink2),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: colors.ink3,
              textDirection: Directionality.of(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextKey extends StatelessWidget {
  const _TextKey({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s4,
          vertical: Space.s4,
        ),
        child: Text(
          label,
          style: AppText.metaBase.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: enabled ? colors.line2 : colors.line,
              ),
            ),
            child: Icon(
              icon,
              size: 16,
              color: enabled ? colors.ink : colors.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

/// A ruler of ticks with the played part filled. The app keeps no amplitude,
/// so a waveform would be a drawing of data that does not exist.
class _TickRulePainter extends CustomPainter {
  const _TickRulePainter({
    required this.progress,
    required this.line,
    required this.signal,
  });

  final double progress;
  final Color line;
  final Color signal;

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 4.0;
    final count = (size.width / spacing).floor();
    if (count <= 0) return;
    final played = (count * progress).round();
    final paint = Paint()..strokeWidth = 1;
    for (var i = 0; i < count; i++) {
      final x = i * spacing + 0.5;
      final tall = i % 4 == 0;
      final height = tall ? size.height : size.height * 0.6;
      paint.color = i < played ? signal : line;
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TickRulePainter old) =>
      old.progress != progress || old.line != line || old.signal != signal;
}
