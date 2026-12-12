part of 'notes_page.dart';

extension _PageView on _NotesPageState {
  Widget _pageView() {
    final colors = AppColors.of(context);
    return BlocBuilder<NotesCubit, NotesState>(
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >= _NotesPageState._wideBreakpoint;
            final selected = widget.controller.selectedNote;

            if (wide && selected == null && !_autoSelected) {
              final first = widget.controller.firstVisibleId;
              if (first != null) {
                _autoSelected = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) widget.controller.select(first);
                });
              }
            }

            final notice = _notice;
            final statusLine = notice == null
                ? null
                : StatusLine(
                    message: notice.message,
                    isError: notice.isError,
                    onRetry: notice.retry,
                  );

            final list = NotesListPane(
              controller: widget.controller,
              onCreate: _createNote,
              onOpenSettings: _openSettings,
            );

            final editor = selected == null
                ? EditorPlaceholder(onCreate: _createNote)
                : NoteEditor(
                    key: ValueKey<String>(selected.id),
                    note: selected,
                    controller: widget.controller,
                    speech: _speech,
                    onMessage: _showMessage,
                    onError: (message, retry) =>
                        _showError(message, retry: retry),
                    footer: statusLine,
                    onDeleted: () {
                      if (wide) {
                        widget.controller.select(
                          widget.controller.firstVisibleId,
                        );
                      } else {
                        widget.controller.select(null);
                      }
                    },
                    onBack: wide ? null : () => widget.controller.select(null),
                    recorder: widget.recorder,
                    player: widget.player,
                    transcriber: widget.transcriber,
                  );

            return PopScope(
              canPop: wide || selected == null,
              onPopInvokedWithResult: (didPop, result) {
                if (!didPop) {
                  _dismissNotice();
                  widget.controller.select(null);
                }
              },
              child: Scaffold(
                backgroundColor: colors.bg,
                body: SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1320),
                      child: wide
                          ? Row(
                              children: <Widget>[
                                SizedBox(
                                  width: 372,
                                  child: ColoredBox(
                                    color: colors.bg,
                                    child: list,
                                  ),
                                ),
                                Container(width: 1, color: colors.line),
                                Expanded(
                                  child: ColoredBox(
                                    color: colors.panel,
                                    child: editor,
                                  ),
                                ),
                              ],
                            )
                          : AnimatedSwitcher(
                              duration: Motion.enter,
                              switchInCurve: Motion.curve,
                              switchOutCurve: Motion.curve,
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                    opacity: animation,
                                    child: child,
                                  ),
                              child: selected == null
                                  ? KeyedSubtree(
                                      key: const ValueKey<String>('list'),
                                      child: Column(
                                        children: <Widget>[
                                          Expanded(child: list),
                                          ?statusLine,
                                        ],
                                      ),
                                    )
                                  : KeyedSubtree(
                                      key: const ValueKey<String>('editor'),
                                      child: ColoredBox(
                                        color: colors.panel,
                                        child: editor,
                                      ),
                                    ),
                            ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
