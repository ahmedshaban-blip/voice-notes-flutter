


import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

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
