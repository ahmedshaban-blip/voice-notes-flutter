part of 'audio_service.dart';

mixin _Window on _Transport {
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

    subs.add(
      player.playerStateStream.listen((state) {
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
          unawaited(
            player.play().catchError((Object error) {
              lastError = _describe(error);
            }),
          );
        }
      }),
    );

    final guard = Timer(window, finish);
    playing = true;
    _onChange?.call();
    unawaited(
      player.play().catchError((Object error) {
        lastError = _describe(error);
        finish();
      }),
    );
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
}
