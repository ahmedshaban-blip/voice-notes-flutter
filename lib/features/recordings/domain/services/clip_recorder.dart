/// What the editor may ask of the microphone.
///
/// The recorder wraps the `record` plugin and the file it writes; a widget
/// should not have to name that to hold one. The implementation is
/// `AudioRecorderService` in the data layer, bound in the composition root.
abstract interface class ClipRecorder {
  /// Called when the phone ends the take by itself: another app took the
  /// microphone, a call came in, or the capture failed. The message says why.
  void Function(String reason)? onStopped;

  /// Why the last [start] failed, for the row.
  String? get startError;

  bool get isRecording;
  DateTime? get startedAt;

  /// How long the take has been running.
  Duration get elapsed;

  Future<bool> hasPermission();
  Future<bool> start(String path);
  Future<bool> isRunning();

  /// Stops and returns the bytes written.
  Future<int> stop();

  Future<void> cancel();
  Future<void> release();
  Future<void> dispose();
}
