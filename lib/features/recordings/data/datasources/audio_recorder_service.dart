import 'dart:async';

import 'package:record/record.dart';

import 'package:voicenotesflutter/features/recordings/domain/services/clip_recorder.dart';

/// Records one voice clip to a file. Wraps the plugin so the editor can be
/// tested against a fake, and so the encoder settings live in one
/// place.
///
/// One instance is used per recording and torn down when the recording ends:
/// `record_android` takes audio focus and the microphone while it records
/// (AudioSessionManager.kt requests `AUDIOFOCUS_GAIN`), so holding the recorder
/// open keeps the output on the capture path and the player silent.

class AudioRecorderService implements ClipRecorder {
  AudioRecorder? _recorder;
  DateTime? _startedAt;
  String? _startError;
  StreamSubscription<RecordStop>? _stops;

  /// Why the last [start] failed, for the row.
  @override
  String? get startError => _startError;

  /// Called when the phone ends the take by itself: another app took the
  /// microphone, a call came in, or the capture failed. The message says why,
  /// so the editor can put it on the row instead of showing a timer that
  /// counts over nothing.
  @override
  void Function(String reason)? onStopped;

  static const RecordConfig config = RecordConfig(
    // Speech only, and already at the rate the recogniser reads: mono 16 kHz,
    // 32 kbps AAC keeps a ten-minute note near 2.5 MB and needs no resampling.
    encoder: AudioEncoder.aacLc,
    bitRate: 32000,
    sampleRate: 16000,
    numChannels: 1,
  );

  AudioRecorder get _instance => _recorder ??= AudioRecorder();

  @override
  Future<bool> hasPermission() async {
    try {
      return await _instance.hasPermission();
    } catch (_) {
      return false;
    }
  }

  @override
  bool get isRecording => _startedAt != null;

  /// When the current recording began, so the editor can show how long it has
  /// been running. Null while nothing is being recorded.
  @override
  DateTime? get startedAt => _startedAt;

  /// How long the current recording has been running.
  @override
  Duration get elapsed {
    final started = _startedAt;
    if (started == null) return Duration.zero;
    return DateTime.now().difference(started);
  }

  /// Starts writing to [path]. Returns false when the recorder refused, and
  /// keeps the reason in [startError].
  @override
  Future<bool> start(String path) async {
    _startError = null;
    try {
      final recorder = _instance;
      _stops ??= recorder.onStopped().listen(_onStopped);
      await recorder.start(config, path: path);
      _startedAt = DateTime.now();
      return true;
    } catch (error) {
      _startError = '$error';
      _startedAt = null;
      await release();
      return false;
    }
  }

  /// True only while the plugin itself says it is capturing, so a start that
  /// reported success but left the microphone closed does not show a timer.
  @override
  Future<bool> isRunning() async {
    try {
      return await _instance.isRecording();
    } catch (_) {
      return false;
    }
  }

  /// The phone ended the take on its own. Our own [stop] clears [_startedAt]
  /// first, so this only fires for a stop we did not ask for.
  void _onStopped(RecordStop stop) {
    if (_startedAt == null) return;
    final error = stop.error;
    final why = (error == null || error.isEmpty)
        ? 'the phone ended the recording (${stop.reason.name})'
        : 'the phone ended the recording: $error';
    onStopped?.call(why);
  }

  /// Stops and returns how long the recording lasted, in milliseconds.
  @override
  Future<int> stop() async {
    final started = _startedAt;
    _startedAt = null;
    try {
      await _instance.stop();
    } catch (_) {}
    // Hand the microphone, the encoder and the audio focus back before anyone
    // tries to play the file that was just written.
    await release();
    if (started == null) return 0;
    return DateTime.now().difference(started).inMilliseconds;
  }

  /// Stops and throws the file away.
  @override
  Future<void> cancel() async {
    _startedAt = null;
    try {
      await _instance.cancel();
    } catch (_) {}
    await release();
  }

  /// Tears the recorder down. A new one is built for the next recording.
  @override
  Future<void> release() async {
    await _stops?.cancel();
    _stops = null;
    onStopped = null;
    final recorder = _recorder;
    _recorder = null;
    if (recorder == null) return;
    try {
      await recorder.dispose();
    } catch (_) {}
  }

  @override
  Future<void> dispose() => release();
}
