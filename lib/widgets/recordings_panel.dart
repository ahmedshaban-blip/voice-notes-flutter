import 'package:material_ui/material_ui.dart';

import '../models/recording.dart';
import '../theme/app_theme.dart';
import '../utils/text_utils.dart';

/// Everything audio for the open note.
///
/// The record button at the top captures a voice clip on its own: no
/// recogniser runs, so the microphone is free and nothing is transcribed
/// unless he asks for it. Under it sits one row per recording kept for this
/// note, dictation audio and voice clips alike, each with play/pause, its
/// position and length, transcribe and delete.
///
/// A row never fails silently: when its audio is gone, or the player refused
/// it, the reason is written under the row, and only the row that is working
/// shows "Working…".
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
    this.maxListHeight = 184,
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
  /// no Transcribe button, only the line in [hint] saying why.
  final bool canTranscribe;
  final double maxListHeight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final count = recordings.length;
    final busy = busyId != null;

    return Container(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              FilledButton.icon(
                key: const ValueKey<String>('clip-record'),
                onPressed: busy ? null : (recording ? onStopRecording : onRecord),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      recording ? colors.signal : colors.accentWash,
                  foregroundColor:
                      recording ? colors.signalInk : colors.accent,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  recording
                      ? Icons.stop_rounded
                      : Icons.fiber_manual_record_rounded,
                  size: 16,
                ),
                label: Text(
                  recording ? 'Stop  ·  ${_clock(elapsed)}' : 'Record',
                  style: AppText.button(colors).copyWith(
                    fontSize: 12.5,
                    color: recording ? colors.signalInk : colors.accent,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  recording
                      ? 'Recording a voice clip. Nothing is being transcribed.'
                      : (count == 0
                          ? 'Records sound only. Add the words later with Transcribe.'
                          : (count == 1
                              ? '1 recording in this note'
                              : '$count recordings in this note')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta(colors).copyWith(
                    color: recording ? colors.signal : colors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          if (recordings.isNotEmpty)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxListHeight),
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.only(top: 6),
                itemCount: recordings.length,
                itemBuilder: (context, index) {
                  final recording = recordings[index];
                  final loaded = loadedId == recording.id;
                  return _ClipRow(
                    recording: recording,
                    playing: loaded && playingId == recording.id,
                    position: loaded ? position : Duration.zero,
                    total: loaded && total > Duration.zero
                        ? total
                        : Duration(milliseconds: recording.durationMs),
                    busy: busyId == recording.id,
                    missing: missing.contains(recording.id),
                    showTranscribe: canTranscribe,
                    note: notes[recording.id],
                    onPlay: () => onPlay(recording),
                    onTranscribe: () => onTranscribe(recording),
                    onDelete: () => onDelete(recording),
                  );
                },
              ),
            ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                hint!,
                style: AppText.meta(colors).copyWith(height: 1.45),
              ),
            ),
        ],
      ),
    );
  }

  static String _clock(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

class _ClipRow extends StatelessWidget {
  const _ClipRow({
    required this.recording,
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
    final id = recording.id;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              _RoundAction(
                key: ValueKey<String>('clip-play-$id'),
                icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                tooltip: missing
                    ? 'The audio file is missing from this phone'
                    : (playing ? 'Pause' : 'Play this recording'),
                onPressed: missing ? null : onPlay,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${recording.label}  ·  ${_stamp(recording.created)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label(colors).copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_clock(position)} / ${_clock(total)}',
                      style: AppText.meta(colors),
                    ),
                  ],
                ),
              ),
              if (showTranscribe)
                TextButton(
                  key: ValueKey<String>('clip-transcribe-$id'),
                  onPressed: busy ? null : onTranscribe,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: AppText.button(colors).copyWith(fontSize: 12.5),
                  ),
                  child: Text(busy ? 'Working…' : 'Transcribe'),
                ),
              IconButton(
                key: ValueKey<String>('clip-delete-$id'),
                onPressed: busy ? null : onDelete,
                icon: Icon(Icons.delete_outline_rounded,
                    size: 17, color: colors.inkFaint),
                tooltip: 'Delete this recording, keep the note',
                splashRadius: 18,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(left: 42, top: 2, bottom: 2),
              child: Text(
                note!,
                key: ValueKey<String>('clip-note-$id'),
                textDirection: detectDirection(note!),
                textAlign: TextAlign.start,
                style: AppText.meta(colors).copyWith(
                  height: 1.35,
                  color: missing ? colors.signal : colors.inkMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _stamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.day}/${two(date.month)} ${two(date.hour)}:${two(date.minute)}';
  }

  static String _clock(Duration value) {
    final seconds = value.inSeconds;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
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
        color: enabled ? colors.accentWash : Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(
              icon,
              size: 18,
              color: enabled ? colors.accent : colors.inkFaint,
            ),
          ),
        ),
      ),
    );
  }
}
