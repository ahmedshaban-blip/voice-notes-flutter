import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/core/utils/l10n_date.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/record_key.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/clip_row.dart';
import 'package:voicenotesflutter/features/recordings/presentation/widgets/more_row.dart';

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
              RecordKey(
                recording: recording,
                elapsed: elapsed,
                enabled: !busy,
                onTap: recording ? onStopRecording : onRecord,
              ),
            ],
          ),
          for (var index = 0; index < shown.length; index++)
            ClipRow(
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
            MoreRow(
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
                          ClipRow(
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
