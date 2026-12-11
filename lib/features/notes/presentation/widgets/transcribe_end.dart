part of 'editor_pane.dart';

extension _EditorTranscribeEnd on _NoteEditorState {
  /// Ends a transcribe that could not finish, and says why on the row.
  void _endTranscribe(
    int run,
    String id,
    String message, {
    bool isError = false,
    Recording? retryFor,
  }) {
    if (run != _transcribeRuns) return;
    _transcribing = false;
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = null;
    _wantsListening = false;
    _restartTimer?.cancel();
    // The microphone is not part of reading a file, but a dictation that was
    // still closing must not keep it.
    unawaited(widget.speech.cancel());
    if (!mounted) return;
    _refresh(() {
      _audioBusy = false;
      _busyId = null;
      _listening = false;
      // A failure is said once, on the row it belongs to. The status line
      // keeps only calm endings.
      _status = isError ? null : message;
      _statusIsError = false;
      _rowNotes[id] = message;
    });
    // The row says what happened; the error line says it once, in the layout,
    // with the one action that can fix it.
    if (isError) {
      widget.onError?.call(
        _l10n.transcribeErrorLine,
        retryFor == null ? null : () => unawaited(_transcribeClip(retryFor)),
      );
    }
  }

  /// Said at the end of every failed transcribe.
  String get _kKept => ' ${_l10n.keptNote}';

  /// Plays the recording out loud and lets the recogniser hear it, writing what
  /// it hears into the note. The words arrive one recogniser session at a time.
  Future<void> _transcribeOutLoud(
    Recording recording,
    String path,
    int run,
  ) async {
    _closeSegment();
    final result = await _transcriber.transcribe(
      path: path,
      expected: Duration(milliseconds: recording.durationMs),
      localeId: widget.controller.settings.localeId,
      cancelled: () => run != _transcribeRuns,
      onStatus: (String text) {
        if (!mounted || run != _transcribeRuns) return;
        _phase(text);
      },
      onWords: (String words) {
        if (!mounted || run != _transcribeRuns) return;
        _writeSegment(words);
        _closeSegment();
      },
    );
    if (!mounted || run != _transcribeRuns) return;

    if (!result.ok) {
      final reason = (result.error ?? 'Transcribing failed')
          .replaceFirst(RegExp(r'\.$'), '');
      final facts = result.facts.isEmpty ? '' : ' (${result.facts})';
      _endTranscribe(
        run,
        recording.id,
        '$reason.$facts$_kKept',
        isError: true,
        retryFor: recording,
      );
      return;
    }
    _endTranscribe(
      run,
      recording.id,
      _l10n.transcribedStatus,
    );
    widget.onMessage(_l10n.transcribedMessage);
  }
}
