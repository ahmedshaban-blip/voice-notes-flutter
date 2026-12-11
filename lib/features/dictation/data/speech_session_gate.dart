import 'dart:async';

/// Makes sure one recogniser session is really closed before the next opens.
///
/// The plugin keeps one native recogniser for the whole run and reports the
/// end of a session on its own status channel, which arrives *after* the stop
/// or cancel call returns. Starting the next listen before that end lands is
/// what Android answers with ERROR_CLIENT: the session is opened on top of one
/// that is still closing. So a session is tracked here, and a new one waits
/// for the old one to be really gone.
class SpeechSessionGate {
  bool _open = false;
  Completer<void>? _settled;
  Future<void> _pending = Future<void>.value();

  /// The plugin's own word on whether a session is open.
  void note(String status) {
    if (status == 'listening') {
      _open = true;
      _settled ??= Completer<void>();
    } else if (status == 'notListening' || status == 'done') {
      _open = false;
      final settled = _settled;
      _settled = null;
      if (settled != null && !settled.isCompleted) settled.complete();
    }
  }

  /// Ends the session and lets the recogniser return its final result.
  Future<void> end(Future<void> Function() end) async {
    _pending = _end(end);
    await _pending;
  }

  Future<void> _end(Future<void> Function() end) async {
    final wasOpen = _open;
    _open = false;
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
  Future<void> waitForIdle(Future<void> Function() cancel) async {
    await _pending;
    if (!_open) return;
    final settled = _settled;
    if (settled != null) {
      try {
        await settled.future.timeout(const Duration(milliseconds: 600));
      } on TimeoutException {
        // The plugin never said the session ended; end it here.
      }
    }
    if (_open) await _end(cancel);
  }
}
