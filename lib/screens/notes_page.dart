import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../services/audio_service.dart';
import '../services/backup_service.dart';
import '../services/file_transcription_service.dart';
import '../services/speech_service.dart';
import '../state/notes_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/editor_pane.dart';
import '../widgets/empty_states.dart';
import '../widgets/list_pane.dart';
import '../widgets/settings_sheet.dart';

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

  final NotesController controller;
  final SpeechService? speechService;
  final AudioRecorderService? recorder;
  final AudioPlayerService? player;
  final FileTranscriptionService? transcriber;
  final BackupService backupService;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  static const double _wideBreakpoint = 900;

  late final SpeechService _speech = widget.speechService ?? SpeechService();
  bool _autoSelected = false;

  void _showMessage(String message, {Duration duration = const Duration(seconds: 2)}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: duration),
      );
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
    try {
      final result = await _withProgress(
        'Backing up',
        (report) => widget.backupService.save(
          widget.controller.document,
          recordings: widget.controller.recordings,
          onProgress: report,
        ),
      );
      if (!mounted) return;
      if (result.cancelled) {
        _showMessage('Backup cancelled');
        return;
      }
      final size = describeBytes(result.bytes);
      final clips = result.clips == 0
          ? 'All notes; there were no voice clips to pack.'
          : 'All notes and ${result.clips} voice clip${result.clips == 1 ? '' : 's'}.';
      final missing = result.missingClips == 0
          ? ''
          : ' ${result.missingClips} clip${result.missingClips == 1 ? ' was' : 's were'} left out: their audio is not on this phone.';
      _showMessage(
        'Backup saved as ${result.fileName} ($size). $clips$missing',
        duration: const Duration(seconds: 5),
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Backup failed: $error', duration: const Duration(seconds: 4));
    }
  }

  Future<void> _restore() async {
    try {
      final backup = await _withProgress(
        'Restoring',
        (report) => widget.backupService.pickBackup(onProgress: report),
      );
      if (!mounted) return;
      if (backup == null) {
        _showMessage('Restore cancelled');
        return;
      }
      final added = widget.controller.importDocument(backup.document);
      final clips = await widget.controller.importRecordings(backup.recordings);
      if (!mounted) return;
      if (added == 0 && clips == 0) {
        _showMessage('Nothing new in that backup');
        return;
      }
      _showMessage(_restoreMessage(added, clips, backup), duration: const Duration(seconds: 5));
    } on FormatException {
      if (!mounted) return;
      _showMessage('That file is not a notes backup');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Restore failed: $error', duration: const Duration(seconds: 4));
    }
  }

  /// What a restore did, in one line, including the honest part: an old JSON
  /// backup never carried audio, and a clip the file mentioned can be missing.
  String _restoreMessage(int notes, int clips, BackupRestore backup) {
    final parts = <String>[
      if (notes > 0) '$notes note${notes == 1 ? '' : 's'}',
      if (clips > 0) '$clips voice clip${clips == 1 ? '' : 's'}',
    ];
    final head = 'Restored ${parts.join(' and ')}';
    if (backup.legacy) {
      return '$head. That backup was made before audio was kept in it, so it has no voice clips.';
    }
    if (backup.skippedAudio > 0) {
      return '$head. ${backup.skippedAudio} clip${backup.skippedAudio == 1 ? ' was' : 's were'} missing from the file.';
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
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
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
                if (!didPop) widget.controller.select(null);
              },
              child: Scaffold(
                backgroundColor: colors.paper,
                body: SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1320),
                      child: wide
                          ? Row(
                              children: <Widget>[
                                SizedBox(width: 372, child: list),
                                Container(width: 1, color: colors.line),
                                Expanded(
                                  child: ColoredBox(
                                    color: colors.surface,
                                    child: editor,
                                  ),
                                ),
                              ],
                            )
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(opacity: animation, child: child),
                              child: selected == null
                                  ? KeyedSubtree(
                                      key: const ValueKey<String>('list'),
                                      child: list,
                                    )
                                  : KeyedSubtree(
                                      key: const ValueKey<String>('editor'),
                                      child: ColoredBox(
                                        color: colors.surface,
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
        backgroundColor: colors.surface,
        title: Text(
          title,
          style: AppText.headline(colors).copyWith(fontSize: 17),
        ),
        content: ValueListenableBuilder<BackupProgress>(
          valueListenable: progress,
          builder: (context, value, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: value.fraction,
                    minHeight: 5,
                    backgroundColor: colors.paper,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(height: 14),
                Text(value.detail, style: AppText.meta(colors)),
              ],
            );
          },
        ),
      ),
    );
  }
}
