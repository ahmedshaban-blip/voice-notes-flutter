import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// The plugin reports a code; the row shows a sentence in the user's language
/// picked from the kind. Every code the phone has ever sent is pinned here.
class _Engine extends SpeechToText {
  _Engine({this.ready = true}) : super.withMethodChannel();

  final bool ready;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async => ready;
}

void main() {
  group('mapError', () {
    final service = SpeechService(engine: _Engine());

    SpeechProblemKind kindOf(String code) => service.mapError(code).kind;

    test('silence is not a failure', () {
      expect(kindOf('error_no_match'), SpeechProblemKind.silence);
      expect(kindOf('error_speech_timeout'), SpeechProblemKind.silence);
      expect(service.mapError('error_no_match').isSilence, isTrue);
    });

    test('permission, network and audio are told apart', () {
      expect(kindOf('error_permission'), SpeechProblemKind.permission);
      expect(kindOf('error_permission_denied'), SpeechProblemKind.permission);
      expect(kindOf('error_network'), SpeechProblemKind.network);
      expect(kindOf('error_network_timeout'), SpeechProblemKind.network);
      expect(kindOf('error_audio_error'), SpeechProblemKind.audio);
      expect(kindOf('error_audio'), SpeechProblemKind.audio);
    });

    test('a dropped session is its own kind, not a busy microphone', () {
      expect(kindOf('error_client'), SpeechProblemKind.session);
      expect(kindOf('error_busy'), SpeechProblemKind.busy);
      expect(kindOf('error_recognition_busy'), SpeechProblemKind.busy);
    });

    test('the service and the language have their own kinds', () {
      expect(kindOf('error_too_many_requests'), SpeechProblemKind.server);
      expect(kindOf('error_server'), SpeechProblemKind.server);
      expect(kindOf('error_server_disconnected'), SpeechProblemKind.server);
      expect(kindOf('error_server_timeout'), SpeechProblemKind.server);
      expect(
        kindOf('error_language_not_supported'),
        SpeechProblemKind.language,
      );
      expect(kindOf('error_language_unavailable'), SpeechProblemKind.language);
    });

    test('anything else keeps the Android code in the sentence', () {
      final problem = service.mapError('error_unknown (12)');
      expect(problem.kind, SpeechProblemKind.other);
      expect(problem.message, contains('12'));
      expect(service.mapError('error_weird').kind, SpeechProblemKind.other);
      expect(service.mapError('error_weird').message, contains('error_weird'));
    });

    test('every failure carries a sentence', () {
      // Silence is the one kind with nothing to say: it is not a failure.
      for (final code in <String>[
        'error_permission',
        'error_network',
        'error_audio_error',
        'error_client',
        'error_busy',
        'error_language_not_supported',
        'error_server',
        'error_unknown',
      ]) {
        expect(service.mapError(code).message, isNotEmpty, reason: code);
      }
    });
  });

  group('a phone with no recogniser', () {
    test('says so once instead of throwing', () async {
      final service = SpeechService(engine: _Engine(ready: false));
      expect(await service.ensureReady(), isFalse);
      expect(service.isReady, isFalse);
      expect(service.initProblem?.kind, SpeechProblemKind.unavailable);
      expect(service.initProblem?.message, contains('No speech recogniser'));
    });

    test('a listen that cannot start reports the reason', () async {
      final service = SpeechService(engine: _Engine(ready: false));
      SpeechProblem? reported;
      final started = await service.startListening(
        localeId: 'ar-EG',
        onResult: (result) {},
        onProblem: (SpeechProblem problem) => reported = problem,
      );
      expect(started, isFalse);
      expect(reported?.kind, SpeechProblemKind.unavailable);
    });

    test('no locales are offered when it cannot start', () async {
      final service = SpeechService(engine: _Engine(ready: false));
      expect(await service.availableLocales(), isEmpty);
    });
  });
}
