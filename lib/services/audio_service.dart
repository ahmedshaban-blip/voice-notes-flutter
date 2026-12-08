import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Records one dictation or one voice clip to a file. Wraps the plugin so the
/// editor can be tested against a fake, and so the encoder settings live in one
/// place.
///
/// One instance is used per recording and torn down when the recording ends:
/// `record_android` takes audio focus and the microphone while it records
/// (AudioSessionManager.kt requests `AUDIOFOCUS_GAIN`), so holding the recorder
/// open keeps the output on the capture path and the player silent.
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
      await release();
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
    // Hand the microphone, the encoder and the audio focus back before anyone
    // tries to play the file that was just written.
    await release();
    if (started == null) return 0;
    return DateTime.now().difference(started).inMilliseconds;
  }

  /// Stops and throws the file away.
  Future<void> cancel() async {
    _startedAt = null;
    try {
      await _instance.cancel();
    } catch (_) {}
    await release();
  }

  /// Tears the recorder down. A new one is built for the next recording.
  Future<void> release() async {
    final recorder = _recorder;
    _recorder = null;
    if (recorder == null) return;
    try {
      await recorder.dispose();
    } catch (_) {}
  }

  Future<void> dispose() => release();
}

/// What came of asking the player for a file.
///
/// [error] is the short line the row shows. [superseded] means a newer request
/// took the player over, so this answer belongs to nobody and must not be
/// allowed to overwrite the newer one's result.
class PlaybackResult {
  const PlaybackResult.ready()
      : error = null,
        superseded = false;

  const PlaybackResult.failed(String this.error) : superseded = false;

  const PlaybackResult.superseded()
      : error = null,
        superseded = true;

  final String? error;
  final bool superseded;

  bool get ok => error == null && !superseded;
}

/// Plays one saved recording at a time. The editor only ever needs one.
///
/// Every call reports what happened instead of failing silently: a phone whose
/// output is held, a file that is gone, a player that never starts. The editor
/// puts that line on the row.
class AudioPlayerService {
  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerException>? _errorSub;
  void Function()? _onChange;

  /// One load wins. A second request while the first is still running makes
  /// the first one's answer stale, so it can never blank the newer one.
  int _loads = 0;
  bool _hasSource = false;

  Duration position = Duration.zero;
  Duration total = Duration.zero;
  bool playing = false;

  /// The last failure in words a row can show, or null.
  String? lastError;

  AudioPlayer get _instance => _player ??= AudioPlayer();

  /// True when the player holds a file it can play. Stays true across [stop],
  /// because just_audio keeps the source loaded and reactivates it on play.
  bool get hasSource => _hasSource;

  /// Loads [path] and reports progress through [onChange].
  Future<PlaybackResult> load(String path, {void Function()? onChange}) async {
    final generation = ++_loads;
    _onChange = onChange;
    _hasSource = false;
    lastError = null;

    final file = File(path);
    try {
      if (!await file.exists()) {
        return const PlaybackResult.failed(
          'The audio file is missing from this phone.',
        );
      }
      if (await file.length() == 0) {
        return const PlaybackResult.failed(
          'The audio file is empty, so there is nothing to play.',
        );
      }
    } catch (error) {
      return PlaybackResult.failed('The audio file could not be read: $error');
    }
    if (generation != _loads) return const PlaybackResult.superseded();

    final player = _instance;
    _listen(player);
    try {
      await player.setFilePath(path).timeout(const Duration(seconds: 12));
    } on PlayerInterruptedException {
      // A newer load took the player over mid-flight.
      return generation == _loads
          ? const PlaybackResult.failed('The player restarted before this clip loaded.')
          : const PlaybackResult.superseded();
    } on TimeoutException {
      return const PlaybackResult.failed(
        'The player did not open this recording in time.',
      );
    } catch (error) {
      if (generation != _loads) return const PlaybackResult.superseded();
      return PlaybackResult.failed(_describe(error));
    }
    if (generation != _loads) return const PlaybackResult.superseded();

    _hasSource = true;
    total = player.duration ?? Duration.zero;
    position = Duration.zero;
    _onChange?.call();
    return const PlaybackResult.ready();
  }

  /// Starts or pauses playback. Returns null when it worked, or the line to
  /// show when it did not.
  Future<String?> play() async {
    final player = _instance;
    if (!_hasSource) {
      return 'Nothing is loaded in the player for this recording.';
    }
    lastError = null;
    try {
      if (playing) {
        await player.pause().timeout(const Duration(seconds: 4));
        playing = false;
        _onChange?.call();
        return null;
      }
      if (player.processingState == ProcessingState.completed) {
        await player.seek(Duration.zero).timeout(const Duration(seconds: 4));
      }
      // just_audio's play() future completes when playback *ends*, and never
      // completes at all when the platform refuses to activate
      // (just_audio.dart:1096-1121). Awaiting it is what hung the app, so it is
      // started here and never awaited.
      unawaited(
        player.play().catchError((Object error) {
          lastError = _describe(error);
          _onChange?.call();
        }),
      );
    } on TimeoutException {
      return 'The player did not answer in time.';
    } catch (error) {
      return _describe(error);
    }

    final moved = await _positionMoves(const Duration(milliseconds: 2500));
    if (moved) return null;
    return lastError ??
        'Playback did not start. Another app may be holding the audio output.';
  }

  Future<void> stop() async {
    // The file stays loaded: just_audio keeps the source and reactivates it on
    // the next play(), so clearing this here left the row with a play button
    // that could only answer "Nothing is loaded".
    try {
      await _instance.stop().timeout(const Duration(seconds: 4));
    } catch (_) {}
    position = Duration.zero;
    playing = false;
    _onChange?.call();
  }

  /// Stops and puts the play head back at the start, keeping the file loaded,
  /// so the recogniser hears the clip from its first word.
  Future<void> rewind() async {
    playing = false;
    position = Duration.zero;
    try {
      await _instance.pause().timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      await _instance.seek(Duration.zero).timeout(const Duration(seconds: 4));
    } catch (_) {}
    _onChange?.call();
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _positionSub?.cancel();
    await _errorSub?.cancel();
    try {
      await _instance.dispose();
    } catch (_) {}
  }

  void _listen(AudioPlayer player) {
    if (_stateSub != null) return;
    _stateSub = player.playerStateStream.listen((state) {
      playing =
          state.playing && state.processingState != ProcessingState.completed;
      if (state.processingState == ProcessingState.completed) {
        position = player.position;
      }
      _onChange?.call();
    });
    _positionSub = player.positionStream.listen((value) {
      position = value;
      _onChange?.call();
    });
    // Without this every error the platform reports is dropped on the floor.
    _errorSub = player.errorStream.listen((error) {
      lastError = _describe(error);
      playing = false;
      _onChange?.call();
    });
  }

  /// True once the play head has moved past where it was when we asked.
  Future<bool> _positionMoves(Duration window) {
    final completer = Completer<bool>();
    final start = position;
    StreamSubscription<Duration>? subscription;
    Timer? timer;

    void finish(bool moved) {
      if (completer.isCompleted) return;
      subscription?.cancel();
      timer?.cancel();
      completer.complete(moved);
    }

    timer = Timer(window, () => finish(position > start));
    subscription = _instance.positionStream.listen((value) {
      if (value > start) finish(true);
    });
    return completer.future;
  }

  static String _describe(Object error) {
    if (error is PlayerInterruptedException) {
      return 'The player restarted before this clip loaded.';
    }
    if (error is PlayerException) {
      final message = error.message;
      if (message == null || message.trim().isEmpty) {
        return 'The player refused this recording (${error.code}).';
      }
      return 'The player refused this recording (${error.code}: $message).';
    }
    if (error is TimeoutException) return 'The player did not answer in time.';
    return 'The player failed: $error';
  }
}
