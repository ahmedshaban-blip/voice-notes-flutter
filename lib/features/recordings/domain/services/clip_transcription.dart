import 'package:voicenotesflutter/features/recordings/domain/entities/clip_transcription_result.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/transcribe_support.dart';

/// Turning a saved clip into words.
///
/// The implementation plays the clip out loud and listens with the phone's
/// recogniser, which is why it is a service and not a function: it has to stop
/// what it is doing when the note goes away. `ClipTranscriber` implements it.
abstract interface class ClipTranscription {
  /// Whether this phone can do it at all, and why not when it cannot.
  Future<TranscribeSupport> support();

  /// Plays [path] out loud and writes the words it hears through [onWords],
  /// once per recogniser session. [expected] is the length the app recorded,
  /// used when the player cannot report one. [cancelled] lets the caller end
  /// the run between parts.
  Future<ClipTranscriptionResult> transcribe({
    required String path,
    required Duration expected,
    required void Function(String words) onWords,
    required String localeId,
    void Function(String status)? onStatus,
    bool Function()? cancelled,
  });

  /// Stops the run in flight: no more sound, no more listening.
  Future<void> cancel();
}
