import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/playback_result.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_player.dart';

export 'audio_recorder_service.dart';
export 'package:voicenotesflutter/features/recordings/domain/entities/playback_result.dart';

part 'transport.dart';
part 'window.dart';
/// Plays one saved recording at a time. The editor only ever needs one.
///
/// Every call reports what happened instead of failing silently: a phone whose
/// output is held, a file that is gone, a player that never starts. The editor
/// puts that line on the row.

class AudioPlayerService with _Transport, _Window implements ClipPlayer {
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

  @override
  // ignore: overridden_fields
  void Function()? _onChange;

  @override
  /// One load wins. A second request while the first is still running makes
  /// the first one's answer stale, so it can never blank the newer one.
  int _loads = 0;

  @override
  bool _hasSource = false;

  @override
  Duration position = Duration.zero;

  @override
  Duration total = Duration.zero;

  @override
  bool playing = false;

  @override
  /// The last failure in words a row can show, or null.
  String? lastError;

  @override
  AudioPlayer get _instance => _player ??= AudioPlayer(
        handleInterruptions: _handleInterruptions,
        handleAudioSessionActivation: _handleAudioSessionActivation,
      );

  /// True when the player holds a file it can play. Stays true across [stop],
  /// because just_audio keeps the source loaded and reactivates it on play.
  @override
  bool get hasSource => _hasSource;

  /// True when the player holds nothing it can play right now.
  @override
  bool get isIdle {
    final player = _player;
    return player == null || player.processingState == ProcessingState.idle;
  }

  @override
  /// What the player reports, for a failure line.
  String diagnostics() {
    final player = _player;
    if (player == null) return 'player=none';
    return 'state=${player.processingState.name}, '
        'playing=${player.playing}, '
        'position=${player.position.inMilliseconds}ms, '
        'volume=${player.volume}';
  }

  @override
  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _positionSub?.cancel();
    await _errorSub?.cancel();
    try {
      await _instance.dispose();
    } catch (_) {}
  }

  @override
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

  @override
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

}

String _describe(Object error) {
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
