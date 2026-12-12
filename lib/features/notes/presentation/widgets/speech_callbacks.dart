part of 'editor_pane.dart';

extension _EditorSpeechCallbacks on _NoteEditorState {
  void _onSpeechResult(int session, String heard, bool isFinal) {
    if (!mounted || session != _session) return;
    final words = heard;
    if (!isFinal) {
      // The recogniser is still thinking, but these are the words it believes,
      // and the user can already see them. Put them in the note straight away:
      // waiting for a final result that may never come is how text was lost.
      _refresh(() => _interim = words.trim());
      _writeSegment(words);
      return;
    }
    _silentRestarts = 0;
    if (words.trim().isNotEmpty) _writeSegment(words);
    _closeSegment();
    _refresh(() {
      _interim = '';
      if (!_transcribing) {
        _status = _l10n.listening;
        _statusIsError = false;
      }
    });
  }

  /// Writes the current guess into the note. A guess that continues the last
  /// one replaces it in place, so nothing is duplicated; a guess that starts a
  /// new phrase is inserted after it, so nothing is lost.
  void _writeSegment(String words) {
    final spoken = words.trim();
    if (spoken.isEmpty) return;
    final same =
        _segStart != null &&
        _segText.isNotEmpty &&
        isSameSegment(spoken, _segWords);
    final write = writeSegment(
      _body.value,
      words: spoken,
      start: _segStart,
      previous: _segText,
      replace: same,
    );
    _segStart = write.start;
    _segText = write.inserted;
    _segWords = spoken;
    if (write.value.text == _body.text) return;
    _body.value = write.value;
    widget.controller.editNote(widget.note.id, body: write.value.text);
  }

  /// Ends the current segment. Its words stay in the note; the next ones start
  /// a new segment instead of overwriting them.
  void _closeSegment() {
    _segStart = null;
    _segText = '';
    _segWords = '';
  }

  void _onSpeechProblem(int session, SpeechProblem problem) {
    if (!mounted || session != _session) return;
    if (problem.isSilence) {
      _closeSegment();
      // A pause is not a failure: keep listening until he stops.
      if (_transcribing) return;
      _silentRestarts++;
      if (_wantsListening && _silentRestarts <= 3) {
        _scheduleRestart();
      } else if (_wantsListening) {
        unawaited(_stopDictation(status: _l10n.stoppedNothingHeard));
      }
      return;
    }
    // A transcribe reads a file and never opens the recogniser, so a session
    // that was closing as it started must not be reported on the row.
    if (_transcribing) {
      _closeSegment();
      return;
    }
    unawaited(_stopDictation(status: _problemMessage(problem), isError: true));
  }

  void _onSpeechStatus(int session, String status) {
    if (!mounted || session != _session) return;
    if (status == 'listening') {
      if (!_listening) _refresh(() => _listening = true);
      return;
    }
    if (status == 'done' || status == 'notListening') {
      // The session ended on its own: its words are already in the note, so
      // close the segment and open a new one.
      _closeSegment();
      _refresh(() => _interim = '');
      if (_listening) _refresh(() => _listening = false);
      // The Android recogniser ends a session after a pause; keep the session
      // open across pauses until he stops it.
      if (_wantsListening) _scheduleRestart();
    }
  }

  void _scheduleRestart() {
    if (_restartTimer?.isActive ?? false) return;
    _restartTimer = Timer(const Duration(milliseconds: 350), () {
      if (_wantsListening && mounted) unawaited(_listenOnce());
    });
  }

  void _phase(String text) {
    if (!mounted) return;
    _refresh(() {
      _status = text;
      _statusIsError = false;
    });
  }

  /// The recogniser reports a kind and an English sentence. The sentence is a
  /// service detail; the kind is what the user can act on, in their language.
  String _problemMessage(SpeechProblem problem) {
    final l10n = _l10n;
    return switch (problem.kind) {
      SpeechProblemKind.unavailable => l10n.problemUnavailable,
      SpeechProblemKind.permission => l10n.problemPermission,
      SpeechProblemKind.network => l10n.problemNetwork,
      SpeechProblemKind.audio => l10n.problemAudio,
      SpeechProblemKind.busy => l10n.problemBusy,
      SpeechProblemKind.session => l10n.problemSession,
      SpeechProblemKind.language => l10n.problemLanguage,
      SpeechProblemKind.server => l10n.problemServer,
      SpeechProblemKind.silence => l10n.stoppedNothingHeard,
      SpeechProblemKind.other => l10n.problemOther,
    };
  }

  /// "12 words", or nothing when the body is empty.
  String _wordLabel() {
    final trimmed = _body.text.trim();
    if (trimmed.isEmpty) return '';
    final count = trimmed
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return count == 0 ? '' : _l10n.wordCount(count);
  }
}
