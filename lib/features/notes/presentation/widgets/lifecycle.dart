part of 'editor_pane.dart';

extension _EditorLifecycle on _NoteEditorState {
  void _lifecycleDidChangeDependencies() {
    _problemText = problemTextFor(AppLocalizations.of(context));
    if (!_clipRecorderReady) {
      _clipRecorderReady = true;
      _clipRecorder = EditorClipRecorder(
        cubit: widget.controller,
        noteId: widget.note.id,
        text: RecorderText.of(AppLocalizations.of(context)),
        isMounted: () => mounted,
        isAudioBusy: () => _audioBusy,
        onChanged: () {
          if (mounted) _refresh(() {});
        },
        onStatus: (String message, bool isError) {
          if (!mounted) return;
          _refresh(() {
            _status = message;
            _statusIsError = isError;
          });
        },
        onMessage: widget.onMessage,
        beforeStart: () async {
          if (_wantsListening) await _stopDictation();
        },
        recorder: widget.recorder,
      );
    }
  }

  void _lifecycleInitState() {
    WidgetsBinding.instance.addObserver(this);
    _recordingsSub = widget.controller.stream.listen(
      (_) => _onRecordingsChanged(),
    );
    unawaited(_loadClips());
    unawaited(_checkTranscribeSupport());
  }

  void _lifecycleDidChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    final reallyAway =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    // The recogniser must not keep the microphone while the app is away. A
    // transcribe is the exception while the app is still on screen: it is
    // hearing a clip play out loud, not him, so a dialog or the shade must not
    // end it. Its own deadline ends it if it stalls.
    if (!_transcribing || reallyAway) unawaited(_stopDictation());
    // A voice clip ends only when the app really leaves the screen. `inactive`
    // is also what the microphone permission dialog, the notification shade or
    // any system overlay looks like, and ending the take on that killed the
    // recording at the very moment permission was granted: the counter went
    // back to zero and nothing was captured.
    if (reallyAway) {
      unawaited(_stopClip(because: _l10n.clipStoppedAway));
    }
  }

  void _lifecycleDispose() {
    WidgetsBinding.instance.removeObserver(this);
    _recordingsSub?.cancel();
    _transcribeWatchdog?.cancel();
    unawaited(widget.speech.cancel());
    if (_clipRecorderReady) unawaited(_clipRecorder.dispose());
    unawaited(_playerInstance?.dispose());
    unawaited(_transcribePlayerInstance?.dispose());
    _level.dispose();
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
  }
}
