import 'package:flutter/foundation.dart';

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
