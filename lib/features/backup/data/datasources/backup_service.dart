import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/backup/data/datasources/backup_archive.dart';
import 'package:voicenotesflutter/features/recordings/data/repositories/recordings_repository_impl.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_labels.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_progress.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_pack.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_result.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_restore.dart';

export 'package:voicenotesflutter/features/backup/data/models/backup_labels.dart';
export 'package:voicenotesflutter/features/backup/data/models/backup_progress.dart';
export 'package:voicenotesflutter/features/backup/data/models/backup_pack.dart';
export 'package:voicenotesflutter/features/backup/data/models/backup_result.dart';
export 'package:voicenotesflutter/features/backup/data/models/backup_restore.dart';

part 'writer.dart';
part 'reader.dart';

const String _manifestName = 'manifest.json';
const String _audioFolder = 'audio';
const int _maxAudioBytes = 1500 * 1024 * 1024;

/// The words the progress line uses. English by default so the service stands
/// on its own; the app passes the localized set.
@immutable
class BackupService with _Writer, _Reader {
  const BackupService({this.recordings});
  @override
  /// Where the audio lives. Left null in the app, where it is the real folder
  /// beside the notes; a test passes a repository pointed at a temp folder.
  final RecordingsRepository? recordings;
  static const String manifestName = _manifestName;
  static const String audioFolder = _audioFolder;
  /// One ZIP cannot describe more than 4 GB, and the phone has to have the
  /// room to hold the packed copy before it is handed to the picker.
  static const int maxAudioBytes = _maxAudioBytes;
  static const List<String> _zipMimeTypes = <String>[
    'application/zip',
    'application/octet-stream',
  ];
  static const List<String> _pickMimeTypes = <String>[
    'application/zip',
    'application/json',
    'text/plain',
    'application/octet-stream',
  ];
  @override
  RecordingsRepository get _audio => recordings ?? FileRecordingsRepository();
  /// Packs the notes and the audio into a ZIP in the app's temp folder and
  /// hands it to the save dialog. Nothing is kept in memory whole: the clips
  /// are copied one at a time.
  Future<BackupResult> save(
    NotesDocument document, {
    List<Recording> recordings = const <Recording>[],
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    final stamp = _dateStamp(DateTime.now());
    final fileName = 'voice-notes-$stamp.zip';
    final directory = await getTemporaryDirectory();
    final temp = File('${directory.path}/$fileName');
    final BackupPack pack;
    try {
      pack = await writeArchive(
        document: document,
        recordings: recordings,
        target: temp,
        onProgress: onProgress,
        labels: labels,
      );
    } on FileSystemException catch (error) {
      await _deleteQuietly(temp);
      throw BackupArchiveException(
        'The backup could not be written on this phone: '
        '${error.osError?.message ?? error.message}. Check there is room in storage.',
      );
    } catch (_) {
      await _deleteQuietly(temp);
      rethrow;
    }
    String? path;
    try {
      path = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(
          sourceFilePath: temp.path,
          fileName: fileName,
          mimeTypesFilter: _zipMimeTypes,
        ),
      );
    } finally {
      await _deleteQuietly(temp);
    }
    if (path == null) return const BackupResult.cancelled();
    return BackupResult.saved(
      fileName,
      clips: pack.clips,
      missingClips: pack.missingClips,
      bytes: pack.bytes,
    );
  }
  /// Returns null when he cancels. Throws [FormatException] when the file is
  /// not a notes backup.
  Future<BackupRestore?> pickBackup({
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(
        mimeTypesFilter: _pickMimeTypes,
        localOnly: false,
      ),
    );
    if (path == null) return null;
    return readArchive(File(path), onProgress: onProgress, labels: labels);
  }
}

/// The manifest is the JSON backup this app has always written, plus the
/// recordings index, so the notes in it read back with the same code.
String _manifest(NotesDocument document, List<Recording> packed) {
  final json = <String, dynamic>{
    ...document.toJson(),
    'format': 'voice-notes-backup',
    'backupVersion': 3,
    'created': DateTime.now().millisecondsSinceEpoch,
    'recordings': RecordingsIndex(recordings: packed).toJson(),
  };
  return const JsonEncoder.withIndent('  ').convert(json);
}

Future<List<int>> _readHead(File file, int count) async {
  final handle = await file.open();
  try {
    return await handle.read(count);
  } finally {
    await handle.close();
  }
}

Future<void> _deleteQuietly(File file) async {
  try {
    if (await file.exists()) await file.delete();
  } catch (error) {
    debugPrint('Could not delete ${file.path}: $error');
  }
}

String _dateStamp(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}
