import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

import 'package:voicenotesflutter/features/recordings/data/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/speaker_audio.dart';
import 'package:voicenotesflutter/features/dictation/data/speech_service.dart';
import 'package:voicenotesflutter/features/dictation/data/speech_problem.dart';

/// Whether this phone can turn a saved recording into words at all, and why
/// not when it cannot.
///
/// The native side answers, so the panel can say exactly what is missing
/// instead of offering a button that fails later.
@immutable
class TranscribeSupport {
  const TranscribeSupport._(this.available, this.reason);

  const TranscribeSupport.supported() : this._(true, null);

  const TranscribeSupport.unavailable(String reason) : this._(false, reason);

  final bool available;

  /// `noRecognizer` when the phone has no speech service to listen with.
  final String? reason;

  /// The line the panel shows on a phone that cannot read a recording.
  String get message {
    switch (reason) {
      case 'noRecognizer':
        return 'This phone has no speech recogniser, so it cannot turn a '
            'recording into words. Enable Google speech services, then reopen '
            'the note.';
      default:
        return 'Transcribing a recording is not available on this phone.';
    }
  }
}

/// What came of asking the phone to read one recording.
///
/// The words themselves are handed to the caller as they arrive; this carries
/// the outcome, the reason when there are no words, and the facts of the run so
/// a failure can be reported exactly instead of guessed at.
@immutable
class ClipTranscriptionResult {
  const ClipTranscriptionResult.ok()
      : error = null,
        facts = '',
        played = Duration.zero;

  const ClipTranscriptionResult.failed(
    this.error, {
    this.facts = '',
    this.played = Duration.zero,
  });

  final String? error;
  final String facts;
  final Duration played;

  bool get ok => error == null;
}

/// Turns a saved recording into words by playing it out loud and letting the
/// phone's own recogniser hear it through the microphone.
///
/// This is the dictation route, the one that already works on this phone: a
/// plain `SpeechRecognizer` listening to the microphone. The clip is played
/// through the loudspeaker at the top of the media volume, the recogniser
/// listens, and the words it hears are handed back one part at a time.
///
/// Two things are deliberate here:
///
///  * the player ignores audio-focus interruptions, and anything that pauses
///    it anyway is started again. The recogniser's own service asks for audio
///    focus the moment it opens the microphone, and a player that obeys that
///    request goes quiet a fraction of a second into the clip;
///  * a session the recogniser ends by itself (a long pause, its own length
///    limit) is followed by another one that carries on from where the sound
///    stopped, so a long recording is still read to its end.
class ClipTranscriber {
  ClipTranscriber({
    required SpeechService speech,
    required AudioPlayerService player,
    SpeakerAudio? speaker,
  })  : _speech = speech,
        _player = player,
        _speaker = speaker ?? SpeakerAudio();

  final SpeechService _speech;
  final AudioPlayerService _player;
  final SpeakerAudio _speaker;

  /// One part of the clip per recogniser session. The recogniser has a limit of
  /// its own; 40 s keeps a long note well inside it.
  static const Duration _window = Duration(seconds: 40);

  /// Time given to the recogniser after the sound stops to hand back the last
  /// words it heard.
  static const Duration _settle = Duration(milliseconds: 1400);

  /// A long recording is read in parts, but not for ever.
  static const int _maxSessions = 40;

  int _runs = 0;
  int _sessions = 0;

  Future<TranscribeSupport>? _support;

  /// Asked once: a phone does not grow a speech service while the app runs.
  Future<TranscribeSupport> support() => _support ??= _ask();

  Future<TranscribeSupport> _ask() async {
    final ready = await _speech.ensureReady();
    if (!ready) return const TranscribeSupport.unavailable('noRecognizer');
    return const TranscribeSupport.supported();
  }

  /// Stops the run in flight: no more sound, no more listening, the volume put
  /// back. Called when the editor's deadline fires or the note goes away.
  Future<void> cancel() async {
    _runs++;
    _sessions++;
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _speech.cancel();
    } catch (_) {}
    await _speaker.restore();
  }

  /// Plays [path] out loud and writes the words it hears through [onWords],
  /// once per recogniser session.
  ///
  /// [expected] is the length the app recorded for the clip; it is only used
  /// when the player cannot report a length of its own. [cancelled] lets the
  /// caller end the run between parts.
  Future<ClipTranscriptionResult> transcribe({
    required String path,
    required Duration expected,
    required void Function(String words) onWords,
    required String localeId,
    void Function(String status)? onStatus,
    bool Function()? cancelled,
  }) async {
    final run = ++_runs;
    bool stopped() => run != _runs || (cancelled?.call() ?? false);

    final prep = await _speaker.prepare();
    if (!prep.speakerIsClear) {
      await _speaker.restore();
      return ClipTranscriptionResult.failed(
        '${prep.externalName} connected, so the clip would play into them '
        "instead of the phone's speaker, where the microphone cannot hear it. "
        'Disconnect and try again',
      );
    }

    var played = Duration.zero;
    var sessions = 0;
    var heard = 0;
    var loudest = 0.0;
    var partials = 0;
    var problem = '';

    try {
      final loaded = await _player.load(path);
      if (!loaded.ok) {
        return ClipTranscriptionResult.failed(
          loaded.error ?? 'That recording could not be opened',
        );
      }
      final total = _player.total > Duration.zero ? _player.total : expected;

      while (sessions < _maxSessions && !stopped()) {
        final remaining =
            total > Duration.zero ? total - _player.position : _window;
        if (total > Duration.zero &&
            remaining <= const Duration(milliseconds: 400)) {
          break;
        }
        final window = remaining > Duration.zero && remaining < _window
            ? remaining
            : _window;
        sessions++;
        onStatus?.call(sessions == 1
            ? 'Playing the clip out loud so the phone can hear it…'
            : 'Playing the rest of the clip (part ${sessions + 1})…');
        final attempt = await _oneSession(
          window: window,
          localeId: localeId,
          stopped: stopped,
          onLevel: (double value) {
            if (value > loudest) loudest = value;
          },
          onPartial: () => partials++,
        );
        played += attempt.played;
        if (attempt.problem.isNotEmpty) problem = attempt.problem;
        if (attempt.words.isNotEmpty) {
          heard++;
          onWords(attempt.words);
        }
        if (stopped()) break;
        // A clip of unknown length is one pass; a session that played nothing
        // and heard nothing is not worth repeating.
        if (total <= Duration.zero) break;
        if (attempt.words.isEmpty &&
            attempt.played < const Duration(milliseconds: 600)) {
          break;
        }
      }
    } catch (error) {
      return ClipTranscriptionResult.failed(
        'The clip could not be played: $error',
        played: played,
      );
    } finally {
      // A late callback from the last session must find nothing to write into.
      _sessions++;
      try {
        await _player.stop();
      } catch (_) {}
      await _speaker.restore();
    }

    if (stopped()) {
      return ClipTranscriptionResult.failed('Stopped', played: played);
    }
    if (heard > 0) return ClipTranscriptionResult.ok();

    final seconds = (played.inMilliseconds / 1000).toStringAsFixed(1);
    final facts = 'played $seconds s in $sessions '
        'part${sessions == 1 ? '' : 's'}, loudest level '
        '${loudest.toStringAsFixed(2)}, $partials partial '
        'result${partials == 1 ? '' : 's'}'
        '${problem.isEmpty ? '' : ', $problem'}';
    if (played < const Duration(milliseconds: 600)) {
      return ClipTranscriptionResult.failed(
        'The clip did not play, so the phone heard nothing',
        facts: facts,
        played: played,
      );
    }
    return ClipTranscriptionResult.failed(
      'The phone played the clip but the recogniser heard no words',
      facts: facts,
      played: played,
    );
  }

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
        await Future<void>.delayed(_settle);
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
}

@immutable
class _Attempt {
  const _Attempt({
    required this.played,
    required this.words,
    required this.problem,
  });

  final Duration played;
  final String words;
  final String problem;
}
