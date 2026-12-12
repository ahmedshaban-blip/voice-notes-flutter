import 'dart:async';

import 'package:voicenotesflutter/features/recordings/data/datasources/speaker_audio.dart';
import 'package:voicenotesflutter/features/dictation/domain/services/speech_engine.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_player.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_transcription.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/transcribe_support.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/clip_transcription_result.dart';
import 'package:flutter/foundation.dart';

export 'package:voicenotesflutter/features/recordings/domain/entities/transcribe_support.dart';
export 'package:voicenotesflutter/features/recordings/domain/entities/clip_transcription_result.dart';

part 'session.dart';

/// Whether this phone can turn a saved recording into words at all, and why
/// not when it cannot.
///
/// The native side answers, so the panel can say exactly what is missing
/// instead of offering a button that fails later.

class ClipTranscriber implements ClipTranscription {
  ClipTranscriber({
    required SpeechEngine speech,
    required ClipPlayer player,
    SpeakerAudio? speaker,
  }) : _speech = speech,
       _player = player,
       _speaker = speaker ?? SpeakerAudio();

  final SpeechEngine _speech;
  final ClipPlayer _player;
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
  @override
  Future<TranscribeSupport> support() => _support ??= _ask();

  /// Plays [path] out loud and writes the words it hears through [onWords],
  /// once per recogniser session.
  ///
  /// [expected] is the length the app recorded for the clip; it is only used
  /// when the player cannot report a length of its own. [cancelled] lets the
  /// caller end the run between parts.
  @override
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
        final remaining = total > Duration.zero
            ? total - _player.position
            : _window;
        if (total > Duration.zero &&
            remaining <= const Duration(milliseconds: 400)) {
          break;
        }
        final window = remaining > Duration.zero && remaining < _window
            ? remaining
            : _window;
        sessions++;
        onStatus?.call(
          sessions == 1
              ? 'Playing the clip out loud so the phone can hear it…'
              : 'Playing the rest of the clip (part ${sessions + 1})…',
        );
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
    final facts =
        'played $seconds s in $sessions '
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

  @override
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
