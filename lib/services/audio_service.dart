import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:record/record.dart';

/// Records one voice clip to a file. Wraps the plugin so the editor can be
/// tested against a fake, and so the encoder settings live in one
/// place.
///
/// One instance is used per recording and torn down when the recording ends:
/// `record_android` takes audio focus and the microphone while it records
/// (AudioSessionManager.kt requests `AUDIOFOCUS_GAIN`), so holding the recorder
/// open keeps the output on the capture path and the player silent.
class AudioRecorderService {
  AudioRecorder? _recorder;
  DateTime? _startedAt;
  String? _startError;
  StreamSubscription<RecordStop>? _stops;

  /// Why the last [start] failed, for the row.
  String? get startError => _startError;

  /// Called when the phone ends the take by itself: another app took the
  /// microphone, a call came in, or the capture failed. The message says why,
  /// so the editor can put it on the row instead of showing a timer that
  /// counts over nothing.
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

  /// Starts writing to [path]. Returns false when the recorder refused, and
  /// keeps the reason in [startError].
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
  /// [handleInterruptions] false keeps the player going when something else
  /// asks for the audio focus, and [handleAudioSessionActivation] false stops
  /// it from asking for the focus itself. The transcribe needs both: the
  /// recogniser's service takes the focus when it opens the microphone, and a
  /// player that obeys that goes quiet a fraction of a second into the clip.
  AudioPlayerService({
    bool handleInterruptions = true,
    bool handleAudioSessionActivation = true,
  })  : _handleInterruptions = handleInterruptions,
        _handleAudioSessionActivation = handleAudioSessionActivation;

  final bool _handleInterruptions;
  final bool _handleAudioSessionActivation;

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

  AudioPlayer get _instance => _player ??= AudioPlayer(
        handleInterruptions: _handleInterruptions,
        handleAudioSessionActivation: _handleAudioSessionActivation,
      );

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
  Future<String?> play({
    Duration confirmWindow = const Duration(milliseconds: 2500),
  }) async {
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

    final moved = await _positionMoves(confirmWindow);
    if (moved && _instance.playing) return null;
    // We measured one thing: the play head did not move (or the player does not
    // say it is playing) in the window. We do not know why, so say only that,
    // and carry what the player reported so the next report has evidence.
    return lastError ??
        'The clip did not start playing, so the phone heard nothing. '
            '(${diagnostics()})';
  }

  /// Plays from wherever the clip is and comes back when it ends, when
  /// [window] has passed, or when [until] completes. True means the clip
  /// reached its own end.
  ///
  /// Nothing is allowed to pause this playback quietly: a pause that came from
  /// somewhere else is started again, so a clip the recogniser is listening to
  /// is not cut off a fraction of a second in.
  Future<bool> playFor(Duration window, {Future<void>? until}) async {
    final player = _instance;
    if (!_hasSource) return false;
    if (player.processingState == ProcessingState.completed) {
      try {
        await player.seek(Duration.zero);
      } catch (_) {}
    }

    var completed = false;
    var resumes = 0;
    final done = Completer<void>();
    final subs = <StreamSubscription<PlayerState>>[];

    void finish() {
      if (!done.isCompleted) done.complete();
    }

    subs.add(player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        completed = true;
        finish();
        return;
      }
      if (done.isCompleted) return;
      if (!state.playing &&
          resumes < 8 &&
          state.processingState != ProcessingState.idle &&
          state.processingState != ProcessingState.loading) {
        resumes++;
        unawaited(player.play().catchError((Object error) {
          lastError = _describe(error);
        }));
      }
    }));

    final guard = Timer(window, finish);
    playing = true;
    _onChange?.call();
    unawaited(player.play().catchError((Object error) {
      lastError = _describe(error);
      finish();
    }));
    if (until != null) unawaited(until.then((_) => finish()));

    await done.future;
    guard.cancel();
    for (final sub in subs) {
      await sub.cancel();
    }
    if (!completed) {
      try {
        await player.pause();
      } catch (_) {}
    }
    playing = false;
    _onChange?.call();
    return completed;
  }

  /// Moves the play head, so a part of the clip can be played on its own.
  Future<void> seekTo(Duration position) async {
    try {
      await _instance.seek(position).timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// True when the player holds nothing it can play right now.
  bool get isIdle {
    final player = _player;
    return player == null || player.processingState == ProcessingState.idle;
  }

  /// What the player reports, for a failure line.
  String diagnostics() {
    final player = _player;
    if (player == null) return 'player=none';
    return 'state=${player.processingState.name}, '
        'playing=${player.playing}, '
        'position=${player.position.inMilliseconds}ms, '
        'volume=${player.volume}';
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
