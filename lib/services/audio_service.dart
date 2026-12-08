import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Records one dictation to a file. Wraps the plugin so the editor can be
/// tested against a fake, and so the encoder settings live in one place.
class AudioRecorderService {
  AudioRecorder? _recorder;
  DateTime? _startedAt;

  static const RecordConfig config = RecordConfig(
    // Speech only: mono, 32 kbps AAC keeps a ten-minute note near 2.5 MB.
    encoder: AudioEncoder.aacLc,
    bitRate: 32000,
    sampleRate: 44100,
    numChannels: 1,
  );

  AudioRecorder get _instance => _recorder ??= AudioRecorder();

  Future<bool> hasPermission() async {
    try {
      return await _instance.hasPermission();
    } catch (_) {
      return false;
    }
  }

  bool get isRecording => _startedAt != null;

  /// When the current recording began, so the editor can show how long it has
  /// been running. Null while nothing is being recorded.
  DateTime? get startedAt => _startedAt;

  /// How long the current recording has been running.
  Duration get elapsed {
    final started = _startedAt;
    if (started == null) return Duration.zero;
    return DateTime.now().difference(started);
  }

  /// Starts writing to [path]. Returns false when the recorder refused.
  Future<bool> start(String path) async {
    try {
      await _instance.start(config, path: path);
      _startedAt = DateTime.now();
      return true;
    } catch (_) {
      _startedAt = null;
      return false;
    }
  }

  /// Stops and returns how long the recording lasted, in milliseconds.
  Future<int> stop() async {
    final started = _startedAt;
    _startedAt = null;
    try {
      await _instance.stop();
    } catch (_) {}
    if (started == null) return 0;
    return DateTime.now().difference(started).inMilliseconds;
  }

  /// Stops and throws the file away.
  Future<void> cancel() async {
    _startedAt = null;
    try {
      await _instance.cancel();
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _instance.dispose();
    } catch (_) {}
  }
}

/// Plays one saved recording at a time. The editor only ever needs one.
class AudioPlayerService {
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;

  AudioPlayer get _instance => _player ??= AudioPlayer();

  Duration position = Duration.zero;
  Duration total = Duration.zero;
  bool playing = false;

  /// Loads [path] and reports progress through [onChange].
  Future<bool> load(String path, {void Function()? onChange}) async {
    try {
      final player = _instance;
      await player.setFilePath(path);
      total = player.duration ?? Duration.zero;
      await _stateSub?.cancel();
      _stateSub = player.playerStateStream.listen((state) {
        playing = state.playing && state.processingState != ProcessingState.completed;
        onChange?.call();
      });
      // One listener per loaded file: without this every load left another
      // position stream reporting into the same field.
      await _positionSub?.cancel();
      _positionSub = player.positionStream.listen((value) {
        position = value;
        onChange?.call();
      });
      onChange?.call();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> play() async {
    try {
      if (playing) {
        await _instance.pause();
      } else {
        if (_instance.processingState == ProcessingState.completed) {
          await _instance.seek(Duration.zero);
        }
        await _instance.play();
      }
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _instance.stop();
    } catch (_) {}
    position = Duration.zero;
    playing = false;
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _positionSub?.cancel();
    try {
      await _instance.dispose();
    } catch (_) {}
  }
}
