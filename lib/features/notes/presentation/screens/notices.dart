part of 'notes_page.dart';

extension _Notices on _NotesPageState {
  /// An error stays until the user acts on it. A plain confirmation goes away
  /// on its own, the way the snackbar used to.
  void _show(String message, {bool isError = false, VoidCallback? retry}) {
    _noticeTimer?.cancel();
    _refresh(
      () => _notice = AppNotice(message, isError: isError, retry: retry),
    );
    if (!isError) {
      _noticeTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) _refresh(() => _notice = null);
      });
    }
  }

  void _showMessage(String message) => _show(message);

  void _showError(String message, {VoidCallback? retry}) =>
      _show(message, isError: true, retry: retry);

  void _dismissNotice() {
    _noticeTimer?.cancel();
    if (_notice != null) _refresh(() => _notice = null);
  }
}
