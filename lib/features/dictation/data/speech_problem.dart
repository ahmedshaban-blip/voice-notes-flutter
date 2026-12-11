import 'package:flutter/foundation.dart';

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
