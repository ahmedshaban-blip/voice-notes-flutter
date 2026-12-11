part of 'notes_page.dart';

extension _SettingsAction on _NotesPageState {
  void _openSettings() {
    SettingsSheet.show(
      context,
      controller: widget.controller,
      onBackup: _backup,
      onRestore: _restore,
    );
  }
}
