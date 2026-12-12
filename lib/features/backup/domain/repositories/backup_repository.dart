import 'package:voicenotesflutter/features/backup/domain/entities/backup_labels.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_progress.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_restore.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_result.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

/// Packing the notes and their audio into one file, and reading one back.
///
/// The two calls behind the backup and restore rows in Settings. `BackupService`
/// implements it; the screen depends on this, so the file dialogs and the ZIP
/// stay inside the feature.
abstract interface class BackupRepository {
  /// Packs the document and [recordings] and hands the file to the save dialog.
  Future<BackupResult> save(
    NotesDocument document, {
    List<Recording> recordings,
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels,
  });

  /// Asks for a file and reads it. Null when the user backed out.
  Future<BackupRestore?> pickBackup({
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels,
  });
}
