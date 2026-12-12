import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/audio_service.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/clip_transcriber.dart';
import 'package:voicenotesflutter/features/recordings/data/datasources/speaker_audio.dart';
import 'package:voicenotesflutter/features/dictation/data/datasources/speech_service.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// Reading a recording is the part that fails on a real phone in the most
/// confusing ways: a headset takes the sound, the clip does not play, the
/// recogniser hears nothing. Each of those has its own ending here.
class _ScriptedSpeech extends SpeechService {
  _ScriptedSpeech({this.ready = true, this.words = ''});

  final bool ready;
  final String words;

  int starts = 0;
  int stops = 0;
  bool cancelled = false;

  @override
  Future<bool> ensureReady() async => ready;

  @override
  Future<bool> startSession({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
    Duration pauseFor = const Duration(seconds: 4),
    Duration listenFor = const Duration(minutes: 5),
  }) async {
    starts++;
    onStatus?.call('listening');
    onLevel?.call(0.7);
    if (words.isNotEmpty) {
      onResult(
        SpeechRecognitionResult(<SpeechRecognitionWords>[
          SpeechRecognitionWords(words, null, 0.9),
        ], ResultType.finalResult.value),
      );
    }
    onStatus?.call('done');
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
  }
}

class _ScriptedPlayer extends AudioPlayerService {
  _ScriptedPlayer({
    this.loadResult = const PlaybackResult.ready(),
    this.length = const Duration(seconds: 3),
  });

  final PlaybackResult loadResult;
  final Duration length;
  int plays = 0;
  bool stopped = false;
  bool completed = true;

  @override
  Future<PlaybackResult> load(String path, {void Function()? onChange}) async {
    total = length;
    position = Duration.zero;
    return loadResult;
  }

  @override
  Future<bool> playFor(Duration window, {Future<void>? until}) async {
    plays++;
    position = total;
    return completed;
  }

  @override
  Future<void> stop() async {
    stopped = true;
    position = Duration.zero;
  }

  @override
  bool get hasSource => true;
}

class _ScriptedSpeaker extends SpeakerAudio {
  _ScriptedSpeaker({
    this.prep = const SpeakerPrep(
      volume: 7,
      maxVolume: 7,
      raised: true,
      external: <String>[],
    ),
  });

  final SpeakerPrep prep;
  int restores = 0;

  @override
  Future<SpeakerPrep> prepare() async => prep;

  @override
  Future<void> restore() async {
    restores++;
  }
}

ClipTranscriber build({
  SpeechService? speech,
  AudioPlayerService? player,
  SpeakerAudio? speaker,
}) => ClipTranscriber(
  speech: speech ?? _ScriptedSpeech(),
  player: player ?? _ScriptedPlayer(),
  speaker: speaker ?? _ScriptedSpeaker(),
);

void main() {
  test('a phone with a recogniser can transcribe', () async {
    expect((await build().support()).available, isTrue);
  });

  test('a phone without one says why', () async {
    final support = await build(speech: _ScriptedSpeech(ready: false))
        .support();
    expect(support.available, isFalse);
    expect(support.reason, 'noRecognizer');
    expect(support.message, contains('no speech recogniser'));
  });

  test('the words the phone hears are handed back', () async {
    final speech = _ScriptedSpeech(words: 'hello there');
    final player = _ScriptedPlayer();
    final heard = <String>[];
    final result = await build(speech: speech, player: player).transcribe(
      path: '/tmp/clip.m4a',
      expected: const Duration(seconds: 3),
      localeId: 'ar-EG',
      onWords: heard.add,
    );
    expect(result.ok, isTrue);
    expect(result.error, isNull);
    expect(heard, <String>['hello there']);
    expect(player.plays, 1);
    expect(speech.starts, 1);
  });

  test('headphones in the way stop it before it starts', () async {
    final speaker = _ScriptedSpeaker(
      prep: const SpeakerPrep(
        volume: 7,
        maxVolume: 7,
        raised: false,
        external: <String>['Bluetooth headphones'],
      ),
    );
    final player = _ScriptedPlayer();
    final result = await build(speaker: speaker, player: player).transcribe(
      path: '/tmp/clip.m4a',
      expected: const Duration(seconds: 3),
      localeId: 'ar-EG',
      onWords: (String words) {},
    );
    expect(result.ok, isFalse);
    expect(result.error, contains('Bluetooth headphones'));
    expect(player.plays, 0);
    expect(speaker.restores, greaterThan(0));
  });

  test('a clip that will not open says so', () async {
    final player = _ScriptedPlayer(
      loadResult: const PlaybackResult.failed(
        'The audio file is missing from this phone.',
      ),
    );
    final result = await build(player: player).transcribe(
      path: '/tmp/clip.m4a',
      expected: const Duration(seconds: 3),
      localeId: 'ar-EG',
      onWords: (String words) {},
    );
    expect(result.ok, isFalse);
    expect(result.error, contains('missing from this phone'));
  });

  test('a clip that plays but is not heard says what happened', () async {
    final result = await build(speech: _ScriptedSpeech()).transcribe(
      path: '/tmp/clip.m4a',
      expected: const Duration(seconds: 3),
      localeId: 'ar-EG',
      onWords: (String words) {},
    );
    expect(result.ok, isFalse);
    expect(result.error, contains('heard no words'));
    expect(result.facts, contains('played 3.0 s'));
    expect(result.played, const Duration(seconds: 3));
  });

  test(
    'a clip that did not play at all is told apart from one not heard',
    () async {
      final player = _ScriptedPlayer(length: Duration.zero)..completed = false;
      final result = await build(speech: _ScriptedSpeech(), player: player)
          .transcribe(
            path: '/tmp/clip.m4a',
            expected: Duration.zero,
            localeId: 'ar-EG',
            onWords: (String words) {},
          );
      expect(result.ok, isFalse);
      expect(result.error, contains('did not play'));
    },
  );

  test('cancelling stops the sound, the microphone and the volume', () async {
    final speech = _ScriptedSpeech();
    final player = _ScriptedPlayer();
    final speaker = _ScriptedSpeaker();
    final transcriber = build(speech: speech, player: player, speaker: speaker);
    await transcriber.cancel();
    expect(player.stopped, isTrue);
    expect(speech.cancelled, isTrue);
    expect(speaker.restores, greaterThan(0));
  });

  test('support is asked once', () async {
    final speech = _ScriptedSpeech();
    final transcriber = build(speech: speech);
    await transcriber.support();
    await transcriber.support();
    expect((await transcriber.support()).available, isTrue);
  });
}
