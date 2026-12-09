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

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  void _createNote() {
    widget.controller.createNote();
  }

  Future<void> _backup() async {
    try {
      final result =
          await widget.backupService.save(widget.controller.document);
      if (!mounted) return;
      if (result.cancelled) {
        _showMessage('Backup cancelled');
        return;
      }
      // The file carries notes and collections only; say so at the moment it
      // is written, so nobody thinks the audio travelled with it.
      _showMessage(
        'Backup saved as ${result.fileName} — notes and collections. Audio stays on this phone.',
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Backup failed: $error');
    }
  }

  Future<void> _restore() async {
    try {
      final backup = await widget.backupService.pickBackup();
      if (!mounted) return;
      if (backup == null) {
        _showMessage('Restore cancelled');
        return;
      }
      final added = widget.controller.importDocument(backup);
      if (added == 0) {
        _showMessage('Nothing new in that backup');
      } else {
        _showMessage('Restored $added ${added == 1 ? 'note' : 'notes'}');
      }
    } on FormatException {
      if (!mounted) return;
      _showMessage('That file is not a notes backup');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Restore failed: $error');
    }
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
