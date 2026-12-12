part of 'audio_service.dart';

mixin _Transport on Object {
  void Function()? _onChange;
  int get _loads;
  set _loads(int value);
  bool get _hasSource;
  set _hasSource(bool value);
  Duration get position;
  set position(Duration value);
  Duration get total;
  set total(Duration value);
  bool get playing;
  set playing(bool value);
  String? get lastError;
  set lastError(String? value);
  AudioPlayer get _instance;
  String diagnostics();
  void _listen(AudioPlayer player);
  Future<bool> _positionMoves(Duration window);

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
          ? const PlaybackResult.failed(
              'The player restarted before this clip loaded.',
            )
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

  /// Moves the play head, so a part of the clip can be played on its own.
  Future<void> seekTo(Duration position) async {
    try {
      await _instance.seek(position).timeout(const Duration(seconds: 4));
    } catch (_) {}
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
}
