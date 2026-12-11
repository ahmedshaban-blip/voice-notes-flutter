import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Why dictation stopped. [SpeechProblemKind.silence] is not an error: it is
/// the recogniser reporting that it heard nothing, which the UI uses to decide
/// whether to keep the session open.
enum SpeechProblemKind {
  unavailable,
  permission,
  network,
  audio,
  busy,

  /// The recogniser dropped the session itself (Android ERROR_CLIENT). Nothing
  /// is wrong with the microphone; the session was started on top of one that
  /// had not finished closing.
  session,
  language,
  server,
  silence,
  other,
}

@immutable
class SpeechProblem {
  const SpeechProblem(this.kind, this.message);

  final SpeechProblemKind kind;
  final String message;

  bool get isSilence => kind == SpeechProblemKind.silence;
}

/// Thin wrapper over `speech_to_text`, which talks to the native Android
/// `SpeechRecognizer` service. Nothing here goes through a WebView.
class SpeechService {
  SpeechService({SpeechToText? engine}) : _engine = engine ?? SpeechToText();

  final SpeechToText _engine;

  bool _ready = false;
  SpeechProblem? _initProblem;

  /// The plugin keeps one native recogniser for the whole run and reports the
  /// end of a session on its own status channel, which arrives *after* the
  /// stop or cancel call returns. Starting the next listen before that end
  /// lands is what Android answers with ERROR_CLIENT: the session is opened on
  /// top of one that is still closing. So a session is tracked here, and a new
  /// one waits for the old one to be really gone.
  bool _sessionOpen = false;
  Completer<void>? _settled;
  Future<void> _pending = Future<void>.value();

  bool get isReady => _ready;
  SpeechProblem? get initProblem => _initProblem;
  bool get isListening => _engine.isListening;

  void Function(SpeechRecognitionResult result)? _onResult;
  void Function(double level)? _onLevel;
  void Function(SpeechProblem problem)? _onProblem;
  void Function(String status)? _onStatus;

  /// Initialises the recogniser once and reports whether the phone has a
  /// usable speech service at all.
  Future<bool> ensureReady() async {
    if (_ready) return true;
    _initProblem = null;
    try {
      _ready = await _engine.initialize(
        onError: (error) => _onProblem?.call(mapError(error.errorMsg)),
        onStatus: _onEngineStatus,
        finalTimeout: const Duration(milliseconds: 800),
      );
      if (!_ready) {
        _initProblem = const SpeechProblem(
          SpeechProblemKind.unavailable,
          'No speech recogniser on this phone. Enable Google speech services, then try again.',
        );
      }
    } catch (error) {
      _ready = false;
      _initProblem = SpeechProblem(
        SpeechProblemKind.unavailable,
        'Speech recognition could not start: $error',
      );
    }
    return _ready;
  }

  Future<List<LocaleName>> availableLocales() async {
    if (!await ensureReady()) return const <LocaleName>[];
    try {
      return await _engine.locales();
    } catch (_) {
      return const <LocaleName>[];
    }
  }

  /// Starts a listening session. Returns false when it could not start, after
  /// reporting the reason through [onProblem].
  Future<bool> startListening({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
  }) =>
      startSession(
        localeId: localeId,
        onResult: onResult,
        onProblem: onProblem,
        onLevel: onLevel,
        onStatus: onStatus,
      );

  /// The same session with its own limits. [pauseFor] is how long a silence has
  /// to last before the recogniser ends the session, and [listenFor] its own
  /// ceiling on one session. Dictation keeps the defaults; a transcribe widens
  /// both, because a clip can hold a long pause and is played at its own pace.
  Future<bool> startSession({
    required String localeId,
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(SpeechProblem problem) onProblem,
    void Function(double level)? onLevel,
    void Function(String status)? onStatus,
    Duration pauseFor = const Duration(seconds: 4),
    Duration listenFor = const Duration(minutes: 5),
  }) async {
    _onResult = onResult;
    _onProblem = onProblem;
    _onLevel = onLevel;
    _onStatus = onStatus;

    if (!await ensureReady()) {
      onProblem(_initProblem!);
      return false;
    }

    try {
      if (!await _engine.hasPermission) {
        onProblem(const SpeechProblem(
          SpeechProblemKind.permission,
          'Microphone permission is off. Allow it in Android settings, then try again.',
        ));
        return false;
      }
    } catch (_) {
      // Some Android builds throw instead of answering; let listen() try.
    }

    await _waitForIdle();

    try {
      await _engine.listen(
        onResult: (result) => _onResult?.call(result),
        onSoundLevelChange: (level) => _onLevel?.call(level),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          pauseFor: pauseFor,
          listenFor: listenFor,
          localeId: localeId,
        ),
      );
      return true;
    } catch (error) {
      onProblem(SpeechProblem(
        SpeechProblemKind.other,
        'Could not start the microphone: $error',
      ));
      return false;
    }
  }

  /// Ends the session and lets the recogniser return its final result.
  Future<void> stop() async {
    _pending = _endSession(_engine.stop);
    await _pending;
  }

  /// Ends the session and drops the pending result.
  Future<void> cancel() async {
    _pending = _endSession(_engine.cancel);
    await _pending;
  }

  /// The plugin's own status channel. It is the only trustworthy word on
  /// whether a session is open, so the next listen is gated on it.
  void _onEngineStatus(String status) {
    if (status == 'listening') {
      _sessionOpen = true;
      _settled ??= Completer<void>();
    } else if (status == 'notListening' || status == 'done') {
      _sessionOpen = false;
      final settled = _settled;
      _settled = null;
      if (settled != null && !settled.isCompleted) settled.complete();
    }
    _onStatus?.call(status);
  }

  /// Ends whatever session is open and waits for the recogniser to let go of
  /// the microphone, so the next listen does not open on top of it.
  Future<void> _endSession(Future<void> Function() end) async {
    final wasOpen = _sessionOpen;
    _sessionOpen = false;
    final settled = _settled;
    _settled = null;
    try {
      await end();
    } catch (_) {}
    if (settled != null && !settled.isCompleted) settled.complete();
    // The plugin posts the real stop/cancel to the recogniser's handler, so it
    // is still finishing when this returns. One frame's worth of room is
    // enough for that call to land.
    if (wasOpen) await Future<void>.delayed(const Duration(milliseconds: 120));
  }

  /// Waits until no session is open, ending a stale one if the plugin never
  /// reported its end. Bounded, so a plugin that stays quiet cannot hang a tap.
  Future<void> _waitForIdle() async {
    await _pending;
    if (!_sessionOpen) return;
    final settled = _settled;
    if (settled != null) {
      try {
        await settled.future.timeout(const Duration(milliseconds: 600));
      } on TimeoutException {
        // The plugin never said the session ended; end it here.
      }
    }
    if (_sessionOpen) await _endSession(_engine.cancel);
  }

  SpeechProblem mapError(String code) {
    switch (code) {
      case 'error_no_match':
      case 'error_speech_timeout':
        return const SpeechProblem(SpeechProblemKind.silence, '');
      case 'error_permission':
      case 'error_permission_denied':
        return const SpeechProblem(
          SpeechProblemKind.permission,
          'Microphone permission is off. Allow it in Android settings, then try again.',
        );
      case 'error_network':
      case 'error_network_timeout':
        return const SpeechProblem(
          SpeechProblemKind.network,
          'The speech service needs a connection right now. Check your network and try again.',
        );
      // The Android plugin sends `error_audio_error` for ERROR_AUDIO; the
      // plain `error_audio` spelling never arrived and is kept only so an
      // older plugin still lands here.
      case 'error_audio_error':
      case 'error_audio':
        return const SpeechProblem(
          SpeechProblemKind.audio,
          'The phone could not record audio for the recogniser. Close other apps that use the microphone, then try again.',
        );
      // ERROR_CLIENT is not a busy microphone: it is the recogniser refusing a
      // session it was handed while the previous one was still closing.
      case 'error_client':
        return const SpeechProblem(
          SpeechProblemKind.session,
          'The recogniser dropped the session before it started',
        );
      case 'error_too_many_requests':
        return const SpeechProblem(
          SpeechProblemKind.server,
          'The speech service is refusing new sessions. Wait a moment and try again.',
        );
      case 'error_busy':
      case 'error_recognition_busy':
        return const SpeechProblem(
          SpeechProblemKind.busy,
          'The recogniser is busy. Wait a moment and tap the mic again.',
        );
      case 'error_language_not_supported':
      case 'error_language_unavailable':
        return const SpeechProblem(
          SpeechProblemKind.language,
          'This phone has no speech support for that language. Try Arabic (MSA) or English (US).',
        );
      case 'error_server':
      case 'error_server_disconnected':
      case 'error_server_timeout':
        return const SpeechProblem(
          SpeechProblemKind.server,
          'The speech service dropped its connection',
        );
      default:
        // `error_unknown (12)` carries the Android code, which is worth showing.
        final android = RegExp(r'(\d+)').firstMatch(code)?.group(1);
        return SpeechProblem(
          SpeechProblemKind.other,
          android == null
              ? 'Speech recognition failed ($code).'
              : 'Speech recognition failed (Android error $android).',
        );
    }
  }
}
