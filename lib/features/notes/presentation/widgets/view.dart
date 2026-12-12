part of 'editor_pane.dart';

extension _EditorView on _NoteEditorState {
  Widget _buildView() {
    final colors = AppColors.of(context);
    final bodyDirection = detectDirection(
      _body.text,
      fallback: detectDirection(_title.text),
    );

    return Column(
      children: <Widget>[
        EditorTopBar(
          note: widget.note,
          cubit: widget.controller,
          onBack: widget.onBack,
          onCopy: _copyNote,
          onRequestDelete: _requestDelete,
        ),
        if (_confirmDeleteOpen)
          DeleteNoteBar(
            title: widget.note.displayTitle,
            clipCount: _clips.length,
            onCancel: () => _refresh(() => _confirmDeleteOpen = false),
            onConfirm: () => unawaited(_deleteNow()),
          ),
        Container(height: 1, color: colors.line),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 6),
                      child: TextField(
                        key: const ValueKey<String>('note-title'),
                        controller: _title,
                        onChanged: _onTitleChanged,
                        autofocus: widget.note.isBlank,
                        textInputAction: TextInputAction.next,
                        textDirection: detectDirection(_title.text),
                        cursorColor: colors.accent,
                        cursorWidth: 1.6,
                        style: AppText.displayTitle(colors),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: _l10n.editorTitleHint,
                          hintStyle: AppText.displayTitle(colors)
                              .copyWith(color: colors.inkFaint),
                        ),
                      ),
                    ),
                    Container(height: 1, color: colors.line),
                    Expanded(
                      child: TextField(
                        key: const ValueKey<String>('note-body'),
                        controller: _body,
                        focusNode: _bodyFocus,
                        onChanged: _onBodyChanged,
                        expands: true,
                        maxLines: null,
                        minLines: null,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        textAlignVertical: TextAlignVertical.top,
                        textDirection: bodyDirection,
                        cursorColor: colors.accent,
                        cursorWidth: 1.6,
                        style: AppText.body(colors),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 18,
                          ),
                          hintText: _l10n.editorBodyHint,
                          hintStyle: AppText.body(colors)
                              .copyWith(color: colors.inkFaint),
                        ),
                      ),
                    ),
                    InterimLine(text: _interim, direction: bodyDirection),
                  ],
                ),
              ),
            ),
          ),
        ),
        RecordingsPanel(
          recordings: _clips,
          recording: _clipRecording,
          elapsed: _clipElapsed,
          playingId: _playingId,
          loadedId: _loadedId,
          position: _player.position,
          total: _player.total,
          busyId: _busyId,
          notes: _rowNotes,
          missing: _missing,
          hint: _audioHint,
          canTranscribe: _transcribeSupport?.available ?? false,
          onRecord: () => unawaited(_startClip()),
          onStopRecording: () => unawaited(_stopClip()),
          onPlay: (recording) => unawaited(_togglePlayback(recording)),
          onTranscribe: (recording) => unawaited(_transcribeClip(recording)),
          onDelete: (recording) => unawaited(_deleteClip(recording)),
        ),
        ?widget.footer,
        EditorDock(
          listening: _wantsListening,
          hearingClip: _transcribing,
          level: _level,
          localeId: widget.controller.settings.localeId,
          words: _wordLabel(),
          status: _status,
          statusIsError: _statusIsError,
          direction: bodyDirection,
          onToggleDictation: _toggleDictation,
          onHoldStart: _onHoldStart,
          onHoldEnd: _onHoldEnd,
          onPickLanguage: () => unawaited(_pickLanguage()),
        ),
      ],
    );
  }
}
