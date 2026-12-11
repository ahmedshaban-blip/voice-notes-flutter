part of 'editor_pane.dart';

extension _EditorNoteActions on _NoteEditorState {

  void _onTitleChanged(String value) {
    widget.controller.editNote(widget.note.id, title: value);
    _refresh(() {});
  }

  void _onBodyChanged(String value) {
    widget.controller.editNote(widget.note.id, body: value);
    _refresh(() {});
  }

  Future<void> _copyNote() async {
    final text = <String>[
      if (_title.text.trim().isNotEmpty) _title.text.trim(),
      if (_body.text.trim().isNotEmpty) _body.text.trim(),
    ].join('\n\n');
    if (text.isEmpty) {
      widget.onMessage(_l10n.noteEmpty);
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    widget.onMessage(_l10n.copied);
  }

  void _requestDelete() {
    _refresh(() => _confirmDeleteOpen = true);
  }

  Future<void> _deleteNow() async {
    await _stopDictation();
    widget.controller.deleteNote(widget.note.id);
    widget.onDeleted();
  }
}
