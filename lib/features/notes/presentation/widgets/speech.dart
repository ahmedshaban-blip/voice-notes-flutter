part of 'editor_pane.dart';

extension _EditorSpeech on _NoteEditorState {
  Future<void> _startDictation() async {
    if (_wantsListening || _transcribing) return;
    // One microphone: a voice clip stops before the recogniser takes it.
    if (_clipRecording) await _stopClip();
    HapticFeedback.selectionClick();
    _refresh(() {
      _status = null;
      _statusIsError = false;
      _interim = '';
      _silentRestarts = 0;
    });
    _closeSegment();
    _wantsListening = true;
    // Dictation writes words and nothing else: no recorder runs beside the
    // recogniser, so a dictation never leaves a clip in the note. Only the
    // Record button keeps audio.
    await _listenOnce();
  }

  Future<void> _listenOnce() async {
    if (!_wantsListening || !mounted) return;
    final session = ++_session;
    final started = await widget.speech.startDictation(
      localeId: widget.controller.settings.localeId,
      onResult: (words, isFinal) => _onSpeechResult(session, words, isFinal),
      onProblem: (problem) => _onSpeechProblem(session, problem),
      onLevel: (level) => _level.value = level,
      onStatus: (status) => _onSpeechStatus(session, status),
    );
    if (!mounted) return;
    _refresh(() {
      _listening = started;
      // A transcribe keeps its own words on the row: the clip is what the
      // recogniser is hearing, not him.
      if (started && !_transcribing) {
        _status = _l10n.listening;
        _statusIsError = false;
      }
    });
  }

  Future<void> _stopDictation({String? status, bool isError = false}) async {
    _wantsListening = false;
    _restartTimer?.cancel();
    _closeSegment();
    await widget.speech.stop();
    if (!mounted) return;
    _refresh(() {
      _listening = false;
      _interim = '';
      _level.value = 0;
      _status = status;
      _statusIsError = isError;
    });
  }

  void _toggleDictation() {
    if (_transcribing) return;
    if (_wantsListening) {
      unawaited(_stopDictation());
    } else {
      unawaited(_startDictation());
    }
  }

  void _onHoldStart() {
    if (!_wantsListening) unawaited(_startDictation());
  }

  void _onHoldEnd() {
    if (_wantsListening) unawaited(_stopDictation());
  }

  Future<void> _pickLanguage() async {
    final wasListening = _wantsListening;
    if (wasListening) await _stopDictation();
    if (!mounted) return;
    await showLanguageSheet(context, controller: widget.controller);
    if (wasListening) unawaited(_startDictation());
  }
}
