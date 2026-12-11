import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';

import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/note.dart';
import 'package:voicenotesflutter/core/l10n/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/backup/data/backup_archive.dart';
import 'package:voicenotesflutter/features/recordings/data/recordings_repository_impl.dart';

/// The words the progress line uses. English by default so the service stands
/// on its own; the app passes the localized set.
@immutable
class BackupLabels {
  const BackupLabels({
    this.checking = 'Checking voice clips',
    this.packing = 'Packing voice clips',
    this.unpacking = 'Unpacking voice clips',
  });

  factory BackupLabels.of(AppLocalizations l10n) => BackupLabels(
        checking: l10n.backupChecking,
        packing: l10n.backupPacking,
        unpacking: l10n.backupUnpacking,
      );

  final String checking;
  final String packing;
  final String unpacking;
}

/// How far a backup or a restore has got, for the line under the progress bar.
@immutable
class BackupProgress {
  const BackupProgress({
    required this.label,
    this.done = 0,
    this.total = 0,
    this.bytes = 0,
  });

  /// What is happening: "Packing voice clips", "Unpacking voice clips".
  final String label;

  /// Clips handled so far, and how many there are.
  final int done;
  final int total;

  /// How much audio has been written so far.
  final int bytes;

  /// 0 to 1, or null when the work cannot say how long it is (one file, or
  /// nothing to count yet).
  double? get fraction =>
      total <= 0 ? null : (done / total).clamp(0.0, 1.0);

  String get detail {
    if (total <= 0) return label;
    final size = bytes > 0 ? ' · ${describeBytes(bytes)}' : '';
    return '$label $done of $total$size';
  }
}

/// What a finished backup wrote.
class BackupPack {
  const BackupPack({
    required this.file,
    required this.bytes,
    required this.clips,
    required this.missingClips,
  });

  final File file;
  final int bytes;

  /// Clips that went into the file.
  final int clips;

  /// Clips listed in the notes whose audio is not on this phone any more.
  final int missingClips;
}

class BackupResult {
  const BackupResult._({
    this.fileName,
    this.cancelled = false,
    this.clips = 0,
    this.missingClips = 0,
    this.bytes = 0,
  });

  const BackupResult.cancelled() : this._(cancelled: true);

  const BackupResult.saved(
    String name, {
    int clips = 0,
    int missingClips = 0,
    int bytes = 0,
  }) : this._(
          fileName: name,
          clips: clips,
          missingClips: missingClips,
          bytes: bytes,
        );

  final String? fileName;
  final bool cancelled;
  final int clips;
  final int missingClips;
  final int bytes;
}

/// What a backup file held.
class BackupRestore {
  const BackupRestore({
    required this.document,
    this.recordings = const <Recording>[],
    this.audioFiles = 0,
    this.skippedAudio = 0,
    this.legacy = false,
  });

  final NotesDocument document;

  /// The clips the file carried, already unpacked onto this phone.
  final List<Recording> recordings;

  /// Clips written to the audio folder by this restore.
  final int audioFiles;

  /// Clips the file mentioned that could not be unpacked.
  final int skippedAudio;

  /// An old JSON backup: notes only, no audio in it.
  final bool legacy;
}

/// Backup and restore through the Android system file dialogs (SAF), so the
/// file lands wherever he chooses, usually Downloads, and can be read back.
///
/// A backup is one ZIP: `manifest.json` with the notes, collections and
/// settings, and `audio/` with every voice clip those notes point at. It is
/// packed into the app's own temp folder first and then copied to the chosen
/// place, so a big backup never has to be held in memory.
class BackupService {
  const BackupService({this.recordings});

  /// Where the audio lives. Left null in the app, where it is the real folder
  /// beside the notes; a test passes a repository pointed at a temp folder.
  final RecordingsRepository? recordings;

  static const String manifestName = 'manifest.json';
  static const String audioFolder = 'audio';

  /// One ZIP cannot describe more than 4 GB, and the phone has to have the
  /// room to hold the packed copy before it is handed to the picker.
  static const int maxAudioBytes = 1500 * 1024 * 1024;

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

  /// Packs [document] and the audio of [recordings] into [target]. A clip whose
  /// file is not on the phone any more is left out and counted, instead of
  /// failing the whole backup.
  Future<BackupPack> writeArchive({
    required NotesDocument document,
    List<Recording> recordings = const <Recording>[],
    required File target,
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    final repository = _audio;
    final packed = <Recording>[];
    final sources = <String, File>{};
    var missing = 0;
    var total = 0;

    onProgress?.call(BackupProgress(label: labels.checking));
    for (final recording in recordings) {
      final name = recording.fileName;
      if (!_safeFileName(name)) {
        missing++;
        continue;
      }
      try {
        final file = File(await repository.pathFor(name));
        if (!await file.exists() || await file.length() == 0) {
          missing++;
          continue;
        }
        total += await file.length();
        sources[name] = file;
        packed.add(recording);
      } catch (error) {
        debugPrint('Could not read the audio of ${recording.id}: $error');
        missing++;
      }
    }
    if (total > maxAudioBytes) {
      throw BackupArchiveException(
        'The voice clips add up to ${describeBytes(total)}, more than one backup '
        'can hold comfortably. Delete a few long clips, or back up the notes only.',
      );
    }

    final writer = await BackupArchiveWriter.open(target);
    var failed = false;
    try {
      await writer.addBytes(
        manifestName,
        utf8.encode(_manifest(document, packed)),
      );
      var done = 0;
      var bytes = 0;
      onProgress?.call(
        BackupProgress(label: labels.packing, done: 0, total: packed.length),
      );
      for (final recording in packed) {
        final file = sources[recording.fileName]!;
        await writer.addFile('$audioFolder/${recording.fileName}', file);
        done++;
        bytes += await file.length();
        onProgress?.call(
          BackupProgress(
            label: labels.packing,
            done: done,
            total: packed.length,
            bytes: bytes,
          ),
        );
      }
      await writer.close();
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      if (failed) {
        try {
          await writer.close();
        } catch (_) {}
        await _deleteQuietly(target);
      }
    }
    return BackupPack(
      file: target,
      bytes: await target.length(),
      clips: packed.length,
      missingClips: missing,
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

  /// Reads a backup: a ZIP with the audio, or the JSON file the builds before
  /// 1.0.20 wrote. Throws [FormatException] when it is neither.
  Future<BackupRestore> readArchive(
    File file, {
    void Function(BackupProgress progress)? onProgress,
    BackupLabels labels = const BackupLabels(),
  }) async {
    if (!await file.exists()) {
      throw const FormatException('That file is not on this phone any more.');
    }
    if (!BackupArchive.looksLikeZip(await _readHead(file, 4))) {
      return BackupRestore(
        document: decodeBackup(_stripByteOrderMark(await file.readAsString())),
        legacy: true,
      );
    }

    final archive = await BackupArchive.open(file);
    try {
      if (!archive.has(manifestName)) {
        throw const FormatException('Not a notes backup');
      }
      final decoded = jsonDecode(
        utf8.decode(await archive.readBytes(manifestName), allowMalformed: true),
      );
      if (decoded is! Map) throw const FormatException('Not a notes backup');
      final manifest = decoded.cast<String, dynamic>();
      final document = NotesDocument.fromJson(manifest);
      final index = manifest['recordings'] is Map
          ? RecordingsIndex.fromJson(
              (manifest['recordings'] as Map).cast<String, dynamic>(),
            )
          : const RecordingsIndex();

      final repository = _audio;
      final restored = <Recording>[];
      var unpacked = 0;
      var skipped = 0;
      var bytes = 0;
      var done = 0;
      onProgress?.call(
        BackupProgress(
          label: labels.unpacking,
          done: 0,
          total: index.recordings.length,
        ),
      );
      for (final recording in index.recordings) {
        done++;
        if (!_safeFileName(recording.fileName) ||
            !archive.has('$audioFolder/${recording.fileName}')) {
          skipped++;
        } else {
          try {
            final target = File(await repository.pathFor(recording.fileName));
            final there = await target.exists() && await target.length() > 0;
            if (!there) {
              await target.parent.create(recursive: true);
              await archive.extractTo('$audioFolder/${recording.fileName}', target);
              unpacked++;
              bytes += await target.length();
            }
            restored.add(recording);
          } catch (error) {
            debugPrint('Could not unpack ${recording.fileName}: $error');
            skipped++;
          }
        }
        onProgress?.call(
          BackupProgress(
            label: labels.unpacking,
            done: done,
            total: index.recordings.length,
            bytes: bytes,
          ),
        );
      }
      return BackupRestore(
        document: document,
        recordings: restored,
        audioFiles: unpacked,
        skippedAudio: skipped,
      );
    } finally {
      await archive.close();
    }
  }

  /// The manifest is the JSON backup this app has always written, plus the
  /// recordings index, so the notes in it read back with the same code.
  static String _manifest(NotesDocument document, List<Recording> packed) {
    final json = <String, dynamic>{
      ...document.toJson(),
      'format': 'voice-notes-backup',
      'backupVersion': 3,
      'created': DateTime.now().millisecondsSinceEpoch,
      'recordings': RecordingsIndex(recordings: packed).toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(json);
  }

  static Future<List<int>> _readHead(File file, int count) async {
    final handle = await file.open();
    try {
      return await handle.read(count);
    } finally {
      await handle.close();
    }
  }

  static Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (error) {
      debugPrint('Could not delete ${file.path}: $error');
    }
  }

  static String _dateStamp(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}

/// A name that can be used inside the archive and on disk: no folders, no
/// `..`, nothing that could write outside the audio folder.
bool _safeFileName(String name) =>
    name.isNotEmpty &&
    !name.contains('/') &&
    !name.contains('\\') &&
    name != '.' &&
    name != '..' &&
    !name.startsWith('.');

String _stripByteOrderMark(String raw) =>
    raw.startsWith('\uFEFF') ? raw.substring(1) : raw;

/// Bytes as a person reads them, for the progress line and the messages.
String describeBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

/// Reads every backup shape the app has ever written, and the web version's
/// export:
///   * a plain array of notes (the web app),
///   * `{ "notes": [...] }` (this app, version 1),
///   * `{ "version": 2, "notes": [...], "collections": [...], "settings": {} }`,
///   * the `manifest.json` inside a 1.0.20 ZIP, which is the same object plus
///     a `recordings` list.
NotesDocument decodeBackup(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is List) {
    return NotesDocument(notes: _notesFrom(decoded));
  }
  if (decoded is Map && decoded['notes'] is List) {
    return NotesDocument.fromJson(decoded.cast<String, dynamic>());
  }
  throw const FormatException('Not a notes backup');
}

/// The notes of a backup, whatever else the file carries.
List<Note> decodeNotesBackup(String raw) => decodeBackup(raw).notes;

List<Note> _notesFrom(List<Object?> items) => items
    .whereType<Map>()
    .map((item) => Note.fromJson(item.cast<String, dynamic>()))
    .toList(growable: false);
