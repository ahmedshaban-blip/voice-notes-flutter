import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/data/audio_service.dart';
import 'package:voicenotesflutter/features/backup/data/backup_service.dart';
import 'package:voicenotesflutter/features/recordings/data/clip_transcriber.dart';
import 'package:voicenotesflutter/features/dictation/data/speech_service.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/core/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor_pane.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_states.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/list_pane.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/settings_sheet.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/status_line.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/backup/data/backup_decode.dart';

/// A line the user has to see: what failed, and what is still safe.
@immutable
class AppNotice {
  const AppNotice(this.message, {this.isError = false, this.retry});

  final String message;
  final bool isError;

  /// Runs the failed action again. Null when there is nothing to re-run.
  final VoidCallback? retry;
}

/// Wide screens show list and editor side by side; a phone shows one at a time.
class NotesPage extends StatefulWidget {
  const NotesPage({
    super.key,
    required this.controller,
    this.speechService,
    this.backupService = const BackupService(),
    this.recorder,
    this.player,
    this.transcriber,
  });

  final NotesCubit controller;
  final SpeechService? speechService;
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final ClipTranscriber? transcriber;
  final BackupService backupService;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  static const double _wideBreakpoint = 900;

  late final SpeechService _speech = widget.speechService ?? SpeechService();
  bool _autoSelected = false;
  AppNotice? _notice;
  Timer? _noticeTimer;

  /// An error stays until the user acts on it. A plain confirmation goes away
  /// on its own, the way the snackbar used to.
  void _show(String message, {bool isError = false, VoidCallback? retry}) {
    _noticeTimer?.cancel();
    setState(() => _notice = AppNotice(message, isError: isError, retry: retry));
    if (!isError) {
      _noticeTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _notice = null);
      });
    }
  }

  void _showMessage(String message) => _show(message);

  void _showError(String message, {VoidCallback? retry}) =>
      _show(message, isError: true, retry: retry);

  void _dismissNotice() {
    _noticeTimer?.cancel();
    if (_notice != null) setState(() => _notice = null);
  }

  void _createNote() {
    widget.controller.createNote();
  }

  /// Runs [work] behind a small progress sheet, so a backup of a lot of audio
  /// says what it is doing instead of looking frozen.
  Future<T> _withProgress<T>(
    String title,
    Future<T> Function(void Function(BackupProgress progress) report) work,
  ) async {
    final progress = ValueNotifier<BackupProgress>(BackupProgress(label: title));
    var shown = false;
    if (mounted) {
      shown = true;
      unawaited(showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _BackupProgressSheet(progress: progress, title: title),
      ));
    }
    try {
      return await work((value) => progress.value = value);
    } finally {
      if (shown && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  Future<void> _backup() async {
    final l10n = AppLocalizations.of(context);
    try {
      final result = await _withProgress(
        l10n.backupTitle,
        (report) => widget.backupService.save(
          widget.controller.document,
          recordings: widget.controller.recordings,
          onProgress: report,
          labels: BackupLabels.of(l10n),
        ),
      );
      if (!mounted) return;
      if (result.cancelled) {
        _show(l10n.backupCancelled);
        return;
      }
      final size = describeBytes(result.bytes);
      final clips = result.clips == 0
          ? l10n.backupNoClips
          : l10n.backupClips(result.clips);
      final missing = result.missingClips == 0
          ? ''
          : ' ${l10n.backupMissing(result.missingClips)}';
      _show(l10n.backupSavedAs(result.fileName ?? '', size, clips, missing));
    } catch (error) {
      if (!mounted) return;
      _showError(
        l10n.backupFailed('$error'),
        retry: () => unawaited(_backup()),
      );
    }
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    try {
      final backup = await _withProgress(
        l10n.restoreTitle,
        (report) => widget.backupService.pickBackup(
          onProgress: report,
          labels: BackupLabels.of(l10n),
        ),
      );
      if (!mounted) return;
      if (backup == null) {
        _show(l10n.restoreCancelled);
        return;
      }
      final added = widget.controller.importDocument(backup.document);
      final clips = await widget.controller.importRecordings(backup.recordings);
      if (!mounted) return;
      if (added == 0 && clips == 0) {
        _show(l10n.nothingNew);
        return;
      }
      _show(_restoreMessage(l10n, added, clips, backup));
    } on FormatException {
      if (!mounted) return;
      _showError(l10n.notABackup, retry: () => unawaited(_restore()));
    } catch (error) {
      if (!mounted) return;
      _showError(
        l10n.restoreFailed('$error'),
        retry: () => unawaited(_restore()),
      );
    }
  }

  /// What a restore did, in one line, including the honest part: an old JSON
  /// backup never carried audio, and a clip the file mentioned can be missing.
  String _restoreMessage(
    AppLocalizations l10n,
    int notes,
    int clips,
    BackupRestore backup,
  ) {
    final notePart = notes > 0 ? l10n.restoreNotesPart(notes) : null;
    final clipPart = clips > 0 ? l10n.restoreClipsPart(clips) : null;
    final parts = notePart == null
        ? (clipPart ?? '')
        : (clipPart == null ? notePart : l10n.andJoin(notePart, clipPart));
    final head = l10n.restoredHead(parts);
    if (backup.legacy) return l10n.restoredLegacy(head);
    if (backup.skippedAudio > 0) {
      return l10n.restoredSkipped(head, backup.skippedAudio);
    }
    return head;
  }

  void _openSettings() {
    SettingsSheet.show(
      context,
      controller: widget.controller,
      onBackup: _backup,
      onRestore: _restore,
    );
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return BlocBuilder<NotesCubit, NotesState>(
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _wideBreakpoint;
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
                        widget.controller.select(widget.controller.firstVisibleId);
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
                                  FadeTransition(opacity: animation, child: child),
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

/// A small sheet that says what the backup or the restore is doing, with a bar
/// that fills as each clip is packed or unpacked. It cannot be dismissed: the
/// work finishes in a moment and then the sheet closes itself.
class _BackupProgressSheet extends StatelessWidget {
  const _BackupProgressSheet({required this.progress, required this.title});

  final ValueListenable<BackupProgress> progress;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: colors.panel,
        title: Text(
          title,
          style: AppText.h1.copyWith(fontSize: 17, color: colors.ink),
        ),
        content: ValueListenableBuilder<BackupProgress>(
          valueListenable: progress,
          builder: (context, value, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LinearProgressIndicator(
                  value: value.fraction,
                  minHeight: 2,
                  backgroundColor: colors.line,
                  color: colors.signal,
                ),
                const SizedBox(height: Space.s16),
                Text(
                  value.detail,
                  style: AppText.metaBase.copyWith(color: colors.ink2),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
