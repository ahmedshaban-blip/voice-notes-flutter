import 'dart:async';

import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor/recorder_text.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_recorder.dart';

/// Records one voice clip into a note: the recorder alone, with no recogniser
/// running, so the microphone is never shared with dictation.
///
/// It owns the take that is running, its counter and the file name it writes
/// to; the editor only draws what this reports.
class EditorClipRecorder {
  EditorClipRecorder({
    required this.cubit,
    required this.noteId,
    required this.text,
    required this.isMounted,
    required this.isAudioBusy,
    required this.onChanged,
    required this.onStatus,
    required this.onMessage,
    required this.beforeStart,
    ClipRecorder? recorder,
  }) : _injected = recorder;

  final NotesCubit cubit;
  final String noteId;
  final RecorderText text;

  /// False once the editor is gone: a late native answer must write nothing.
  final bool Function() isMounted;

  /// True while something else in the editor holds the audio.
  final bool Function() isAudioBusy;

  /// Asks the editor to redraw.
  final void Function() onChanged;

  /// Puts a line under the note: the words, and whether they are a failure.
  final void Function(String message, bool isError) onStatus;

  /// Says something once, in the layout.
  final void Function(String message) onMessage;

  /// Ends whatever else holds the microphone, before the recorder takes it.
  final Future<void> Function() beforeStart;

  final ClipRecorder? _injected;
  ClipRecorder? _instance;

  bool _recording = false;
  int _runs = 0;
  String? _fileName;
  Duration _elapsed = Duration.zero;
  Timer? _ticker;

  ClipRecorder get _recorder =>
      _instance ??= _injected ?? AudioRecorderService();

  /// True while a take is running, which is what the counter and the stop
  /// button show.
  bool get recording => _recording;

  /// How long the take has been running.
  Duration get elapsed => _elapsed;

  /// Starts a take. Returns true when the phone is really capturing.
  Future<bool> start() async {
    if (_recording || isAudioBusy()) return false;
    await beforeStart();
    final run = ++_runs;
    final recorder = _recorder;
    // This is the call that shows the microphone prompt on a phone that has
    // never granted it, so the start has to survive the dialog and the window
    // focus going away and coming back.
    final allowed = await recorder.hasPermission();
    if (!isMounted() || run != _runs) return false;
    if (!allowed) {
      onStatus(text.permissionOff, true);
      return false;
    }
    final name = newRecordingFileName();
    final String path;
    try {
      path = await cubit.newRecordingPath(name);
    } catch (error) {
      if (!isMounted()) return false;
      onStatus(text.recordFileFailed('$error'), true);
      return false;
    }
    if (!isMounted() || run != _runs) return false;
    // If the phone ends the take on its own (another app takes the microphone,
    // a call arrives), the row says so instead of a timer that keeps counting
    // over a dead capture.
    recorder.onStopped = (reason) {
      if (!isMounted() || run != _runs) return;
      unawaited(stop(because: reason));
    };
    final started = await recorder.start(path);
    if (!isMounted() || run != _runs) {
      if (started) await recorder.cancel();
      return false;
    }
    if (!started) {
      await cubit.recordingsRepository.deleteFiles(<String>[name]);
      if (!isMounted()) return false;
      final why = recorder.startError;
      onStatus(why == null ? text.notStarted : text.notStartedWith(why), true);
      return false;
    }
    // A start that answers yes but leaves the microphone closed would show a
    // counter running over nothing, so ask the recorder itself.
    final running = await recorder.isRunning();
    if (!isMounted() || run != _runs || !running) {
      await recorder.cancel();
      await cubit.recordingsRepository.deleteFiles(<String>[name]);
      if (!isMounted() || run != _runs) return false;
      onStatus(text.notCapturing, true);
      return false;
    }
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!isMounted()) return;
      _elapsed = recorder.elapsed;
      onChanged();
    });
    _recording = true;
    _fileName = name;
    _elapsed = Duration.zero;
    onStatus(text.recordingNow, false);
    onChanged();
    return true;
  }

  /// Ends the take and keeps it in the note as its own row.
  ///
  /// [because] is set when the phone, not the user, ended the take, so the row
  /// says why instead of looking like a tap that captured nothing.
  Future<void> stop({String? because}) async {
    if (!_recording) return;
    _runs++;
    _ticker?.cancel();
    _ticker = null;
    final recorder = _recorder;
    recorder.onStopped = null;
    final name = _fileName;
    _fileName = null;
    final int ms;
    try {
      ms = await recorder.stop();
    } catch (_) {
      if (isMounted()) {
        _recording = false;
        onChanged();
      }
      return;
    }
    if (!isMounted()) return;
    _recording = false;
    onChanged();
    if (name == null) return;
    if (ms < 500) {
      // A tap that captured nothing: no row, no file.
      await cubit.recordingsRepository.deleteFiles(<String>[name]);
      if (!isMounted()) return;
      onStatus(because ?? text.tooShort, because != null);
      return;
    }
    await cubit.addRecording(
      Recording(
        id: newRecordingId(),
        noteId: noteId,
        fileName: name,
        durationMs: ms,
        created: DateTime.now(),
        source: RecordingSource.standalone,
      ),
    );
    if (!isMounted()) return;
    onStatus(because ?? text.clipSavedStatus, false);
    onMessage(text.clipSavedMessage);
  }

  Future<void> dispose() async {
    _ticker?.cancel();
    _ticker = null;
    await _instance?.release();
  }
}
