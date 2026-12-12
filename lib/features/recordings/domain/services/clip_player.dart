import 'package:voicenotesflutter/features/recordings/domain/entities/playback_result.dart';

/// What the editor may ask of the thing that plays a clip.
///
/// The player wraps `just_audio` and the phone's audio session; a widget should
/// not have to name that to hold one. The implementation is
/// `AudioPlayerService` in the data layer, bound in the composition root.
abstract interface class ClipPlayer {
  bool get hasSource;
  bool get isIdle;
  Duration get position;
  set position(Duration value);
  Duration get total;
  bool get playing;

  Future<PlaybackResult> load(String path, {void Function()? onChange});

  /// Starts or pauses. Null means it worked, otherwise the line to show.
  Future<String?> play({
    Duration confirmWindow = const Duration(milliseconds: 2500),
  });

  Future<void> seekTo(Duration position);
  Future<void> stop();
  Future<void> rewind();

  /// Plays [window] of the clip without letting anything pause it, so a
  /// recogniser listening to the sound is not cut off part way.
  Future<bool> playFor(Duration window, {Future<void>? until});

  Future<void> dispose();

  /// The one-line state of the underlying player, for a bug report.
  String diagnostics();
}
