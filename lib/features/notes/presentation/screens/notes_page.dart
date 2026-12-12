import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_player.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_recorder.dart';
import 'package:voicenotesflutter/features/backup/domain/repositories/backup_repository.dart';
import 'package:voicenotesflutter/features/backup/presentation/backup_labels_of.dart';
import 'package:voicenotesflutter/features/recordings/domain/services/clip_transcription.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_cubit.dart';
import 'package:voicenotesflutter/theme/app_theme.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/editor_pane.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/empty_states.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/list_pane.dart';
import 'package:voicenotesflutter/features/settings/presentation/widgets/settings_sheet.dart';
import 'package:voicenotesflutter/features/notes/presentation/widgets/status_line.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:voicenotesflutter/features/notes/presentation/cubit/notes_state.dart';
import 'package:voicenotesflutter/features/notes/presentation/screens/app_notice.dart';
import 'package:voicenotesflutter/theme/tokens/app_type_scale.dart';
import 'package:voicenotesflutter/core/utils/bytes.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_progress.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_restore.dart';
import 'package:voicenotesflutter/features/dictation/domain/services/speech_engine.dart';

part 'notices.dart';
part 'backup_actions.dart';
part 'settings_action.dart';
part 'page_view.dart';
part 'progress_sheet.dart';

/// A line the user has to see: what failed, and what is still safe.

/// Wide screens show list and editor side by side; a phone shows one at a time.
class NotesPage extends StatefulWidget {
  const NotesPage({
    super.key,
    required this.controller,
    required this.speechService,
    required this.backupService,
    this.recorder,
    this.player,
    this.transcriber,
  });

  final NotesCubit controller;
  final SpeechEngine speechService;
  final ClipRecorder? recorder;
  final ClipPlayer? player;
  final ClipTranscription? transcriber;
  final BackupRepository backupService;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  /// Runs [fn] through setState. The part files call this.
  void _refresh(VoidCallback fn) => setState(fn);

  @override
  Widget build(BuildContext context) => _pageView();
  static const double _wideBreakpoint = 900;
  late final SpeechEngine _speech = widget.speechService;

  /// The backup service, given the repository the notes themselves use.
  late final BackupRepository _backupService = widget.backupService;
  bool _autoSelected = false;
  AppNotice? _notice;
  Timer? _noticeTimer;
  void _createNote() {
    widget.controller.createNote();
  }

  /// Runs [work] behind a small progress sheet, so a backup of a lot of audio
  /// says what it is doing instead of looking frozen.
  Future<T> _withProgress<T>(
    String title,
    Future<T> Function(void Function(BackupProgress progress) report) work,
  ) async {
    final progress = ValueNotifier<BackupProgress>(
      BackupProgress(label: title),
    );
    var shown = false;
    if (mounted) {
      shown = true;
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) =>
              _BackupProgressSheet(progress: progress, title: title),
        ),
      );
    }
    try {
      return await work((value) => progress.value = value);
    } finally {
      if (shown && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }
}
