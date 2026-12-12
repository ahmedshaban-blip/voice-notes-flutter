part of 'editor_pane.dart';

extension _EditorTranscribe on _NoteEditorState {
  /// Adds the words of a recording to the note and keeps the audio where it is.
  ///
  /// The clip is played out loud through the phone's own speaker, at the top of
  /// the media volume, and the recogniser hears it through the microphone: the
  /// route dictation already uses, which works on this phone. No audio is handed
  /// to the recogniser; it listens, exactly as it does when he speaks.
  ///
  /// Nothing here deletes the recording, and nothing can leave the row waiting:
  /// the transcriber always comes back with words or a reason, and a watchdog
  /// armed before the first await ends the row even when it does not.
  Future<void> _transcribeClip(Recording recording) async {
    if (_audioBusy) return;
    final id = recording.id;
    if (!await _ensureTranscribeSupport()) return;
    if (!mounted) return;
    final run = ++_transcribeRuns;
    _transcribing = true;
    _refresh(() {
      _audioBusy = true;
      _busyId = id;
      _audioHint = null;
      _rowNotes.remove(id);
      _status = _l10n.preparing;
      _statusIsError = false;
      _interim = '';
    });

    // Armed before the first await, so nothing below (the file lookup, the
    // decode, the recogniser) can leave the row on "Working…" without a reason.
    _transcribeWatchdog?.cancel();
    _transcribeWatchdog = Timer(_transcribeBudget(recording), () {
      // The run is over whatever the transcriber is still doing: stop the sound
      // and the microphone before the row is cleared.
      unawaited(_transcriber.cancel());
      _endTranscribe(
        run,
        id,
        '${_l10n.transcribeTimeout}$_kKept',
        isError: true,
        retryFor: recording,
      );
    });

    try {
      final path = await widget.controller.pathOf(recording);
      final problem = await widget.controller.fileProblem(
        recording,
        text: _problemText,
      );
      if (!mounted || run != _transcribeRuns) return;
      if (problem != null) {
        _missing = <String>{..._missing, id};
        _endTranscribe(run, id, problem, isError: true, retryFor: recording);
        return;
      }
      // A clip that is still being written cannot be played, and dictation is
      // not a thing to talk over.
      if (_clipRecording) await _stopClip();
      if (_wantsListening) await _stopDictation();
      if (!mounted || run != _transcribeRuns) return;
      // One clip plays at a time: the ordinary player lets go of the file
      // before the transcribe player takes it.
      await _player.stop();
      await _transcribeOutLoud(recording, path, run);
    } catch (error) {
      if (!mounted || run != _transcribeRuns) return;
      _endTranscribe(
        run,
        id,
        '${_l10n.transcribeFailed('$error')}.$_kKept',
        isError: true,
      );
    } finally {
      // Only the run that still owns the row may clear its deadline and its
      // busy state; a watchdog-ended run finishing late must not cancel the
      // deadline of the one that replaced it.
      if (run == _transcribeRuns) {
        _transcribing = false;
        _transcribeWatchdog?.cancel();
        _transcribeWatchdog = null;
        if (mounted) {
          _refresh(() {
            _audioBusy = false;
            _busyId = null;
            _listening = false;
          });
        }
      }
    }
  }

  /// Asks the phone whether it can read a recording, and says on the row when
  /// it cannot. False means the transcribe must not start.
  Future<bool> _ensureTranscribeSupport() async {
    final known = _transcribeSupport;
    if (known != null && known.available) return true;
    final support = await _transcriber.support();
    if (!mounted) return false;
    _refresh(() {
      _transcribeSupport = support;
      if (!support.available) _audioHint = support.message;
    });
    return support.available;
  }

  /// How long one transcribe may take: the clip is played at its own pace, so
  /// it needs about its own length, plus room for the recogniser to open, to
  /// settle after the sound stops, and to hand back its last words.
  static Duration _transcribeBudget(Recording recording) {
    final int ms = recording.durationMs <= 0 ? 60000 : recording.durationMs;
    final int budget = (ms * 1.5 + 90000)
        .round()
        .clamp(120000, 1200000)
        .toInt();
    return Duration(milliseconds: budget);
  }

  /// Asks the phone once whether it can read a recording. A phone that cannot
  /// do it never offers the button, and the panel says why.
  Future<void> _checkTranscribeSupport() async {
    final support = await _transcriber.support();
    if (!mounted) return;
    _refresh(() {
      _transcribeSupport = support;
      _audioHint = support.available ? null : support.message;
    });
  }
}
