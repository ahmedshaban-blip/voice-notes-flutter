import 'package:flutter/foundation.dart';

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
