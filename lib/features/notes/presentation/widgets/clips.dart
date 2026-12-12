part of 'editor_pane.dart';

extension _EditorClips on _NoteEditorState {
  /// Keeps the panel in step with the recordings the controller holds: a note
  /// can gain one (a dictation that just ended) or lose one while it is open.
  void _onRecordingsChanged() {
    final clips = widget.controller.recordingsFor(widget.note.id);
    if (clips.length == _clips.length) {
      var same = true;
      for (var i = 0; i < clips.length; i++) {
        if (clips[i].id != _clips[i].id) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    unawaited(_loadClips());
  }

  /// Loads the recordings of this note and puts the newest into the player, so
  /// its row shows a length straight away.
  ///
  /// One load wins. The controller notifies listeners before it saves, so a
  /// clip can arrive while an earlier load is still in flight; the stale answer
  /// is dropped instead of blanking the row the newer one filled.
  Future<void> _loadClips() async {
    final generation = ++_clipLoads;
    final clips = widget.controller.recordingsFor(widget.note.id);
    if (!mounted) return;
    // The rows go up first: a phone whose player is slow, or refuses the file,
    // must never hide the recordings that are already saved.
    _refresh(() {
      _clips = clips;
      if (clips.isEmpty) {
        _loadedId = null;
        _playingId = null;
      }
    });
    if (clips.isEmpty) return;

    // Which of them still have audio on disk, so a row never offers a play
    // button over a file that is not there.
    final missing = <String>{};
    for (final clip in clips) {
      final problem = await widget.controller.fileProblem(
        clip,
        text: _problemText,
      );
      if (problem != null) {
        missing.add(clip.id);
        _rowNotes[clip.id] = problem;
      }
    }
    if (!mounted || generation != _clipLoads) return;
    _refresh(() => _missing = missing);

    final first = clips.first;
    if (missing.contains(first.id)) {
      _refresh(() {
        _loadedId = null;
        _playingId = null;
      });
      return;
    }
    final path = await widget.controller.pathOf(first);
    final result = await _player.load(path, onChange: _onPlayerChanged);
    if (!mounted || generation != _clipLoads) return;
    _refresh(() {
      if (result.ok) {
        _loadedId = first.id;
      } else {
        _loadedId = null;
        _playingId = null;
        final error = result.error;
        if (error != null) _rowNotes[first.id] = error;
      }
    });
  }

  void _onPlayerChanged() {
    if (!mounted) return;
    _refresh(() {
      _playingId = _player.playing ? _loadedId : null;
    });
  }

  /// Plays or pauses one recording. Only one plays at a time: a row that is
  /// not the loaded one replaces whatever the player held. A failure is
  /// written on the row instead of being swallowed.
  Future<void> _togglePlayback(Recording recording) async {
    if (_audioBusy) return;
    final id = recording.id;
    if (_missing.contains(id)) {
      _refresh(() => _rowNotes[id] = _l10n.missingAudioPlay);
      return;
    }
    _refresh(() => _rowNotes.remove(id));
    // Reload when the player no longer holds this file, not only when another
    // row was the last one loaded.
    if (_loadedId != id || !_player.hasSource) {
      final path = await widget.controller.pathOf(recording);
      final result = await _player.load(path, onChange: _onPlayerChanged);
      if (!mounted) return;
      if (!result.ok) {
        if (result.superseded) return;
        _refresh(() {
          _loadedId = null;
          _playingId = null;
          _rowNotes[id] = result.error ?? _l10n.couldNotOpen;
        });
        return;
      }
      _refresh(() {
        _loadedId = id;
        _audioHint = null;
      });
    }
    final problem = await _player.play();
    if (!mounted) return;
    _refresh(() {
      _playingId = _player.playing ? id : null;
      if (problem == null) {
        _rowNotes.remove(id);
      } else {
        _rowNotes[id] = problem;
      }
    });
  }

  /// Removes one recording and its file. The note and the other recordings
  /// stay exactly as they are.
  Future<void> _deleteClip(Recording recording) async {
    await _player.stop();
    await widget.controller.removeRecording(recording.id);
    _rowNotes.remove(recording.id);
    _missing = <String>{..._missing}..remove(recording.id);
    if (!mounted) return;
    _refresh(() => _playingId = null);
    await _loadClips();
    widget.onMessage(_l10n.clipDeleted);
  }

  /// Starts a voice clip: the recorder alone, no recogniser, so the microphone
  /// is not shared with dictation and nothing is transcribed.
  Future<void> _startClip() async {
    final started = await _clipRecorder.start();
    if (started && mounted) _refresh(() => _audioHint = null);
  }

  /// Ends the voice clip and keeps it in the note as its own row.
  Future<void> _stopClip({String? because}) =>
      _clipRecorder.stop(because: because);
}
