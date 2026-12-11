part of 'clip_transcriber.dart';

extension _Session on ClipTranscriber {
  /// One recogniser session: listen, play [window] of the clip into it, and
  /// come back with whatever it heard.
  Future<_Attempt> _oneSession({
    required Duration window,
    required String localeId,
    required bool Function() stopped,
    required void Function(double level) onLevel,
    required void Function() onPartial,
  }) async {
    final session = ++_sessions;
    var best = '';
    var problem = '';
    final listening = Completer<void>();
    final ended = Completer<void>();

    void end() {
      if (!ended.isCompleted) ended.complete();
    }

    final started = await _speech.startSession(
      localeId: localeId,
      pauseFor: const Duration(seconds: 8),
      listenFor: window + const Duration(seconds: 25),
      onResult: (SpeechRecognitionResult result) {
        if (session != _sessions) return;
        final words = result.recognizedWords.trim();
        if (!result.finalResult) {
          onPartial();
          if (words.isNotEmpty) best = words;
          return;
        }
        if (words.isNotEmpty) best = words;
        end();
      },
      onProblem: (SpeechProblem issue) {
        if (session != _sessions) return;
        if (!issue.isSilence) problem = issue.message;
        end();
      },
      onLevel: (double level) {
        if (session == _sessions) onLevel(level);
      },
      onStatus: (String status) {
        if (session != _sessions) return;
        if (status == 'listening' && !listening.isCompleted) {
          listening.complete();
        }
        if (status == 'done' || status == 'notListening') end();
      },
    );

    if (!started) {
      return _Attempt(
        played: Duration.zero,
        words: best,
        problem: problem.isEmpty ? 'The recogniser did not start' : problem,
      );
    }

    // The sound starts only once the recogniser says it is listening: a clip
    // played into a session that has not opened yet is a clip nobody heard.
    await listening.future.timeout(const Duration(seconds: 8), onTimeout: () {});
    if (stopped()) {
      await _speech.cancel();
      return _Attempt(played: Duration.zero, words: best, problem: problem);
    }

    final from = _player.position;
    final completed = await _player.playFor(window, until: ended.future);
    var played = _player.position - from;
    if (played < Duration.zero) played = Duration.zero;

    if (!ended.isCompleted) {
      if (completed) {
        // The whole clip has been played. Give the recogniser a moment to
        // decide the sentence is over, then ask it for what it heard: without
        // the ask a session can sit there until its own limit runs out.
        await Future<void>.delayed(ClipTranscriber._settle);
      }
      if (session == _sessions) {
        try {
          await _speech.stop();
        } catch (_) {}
      }
    }
    await ended.future.timeout(const Duration(seconds: 10), onTimeout: () {});
    return _Attempt(played: played, words: best, problem: problem);
  }

  /// Stops the run in flight: no more sound, no more listening, the volume put
  /// back. Called when the editor's deadline fires or the note goes away.

  Future<TranscribeSupport> _ask() async {
    final ready = await _speech.ensureReady();
    if (!ready) return const TranscribeSupport.unavailable('noRecognizer');
    return const TranscribeSupport.supported();
  }
}
