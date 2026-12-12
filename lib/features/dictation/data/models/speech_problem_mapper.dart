import 'package:voicenotesflutter/features/dictation/domain/entities/speech_problem.dart';

/// The recogniser reports a code; the row shows a sentence picked from the
/// kind. The table lives apart from the service so it can be read on its own.
SpeechProblem speechProblemFor(String code) {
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
    // The Android plugin sends `error_audio_error` for ERROR_AUDIO; the plain
    // `error_audio` spelling never arrived and is kept only so an older plugin
    // still lands here.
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
