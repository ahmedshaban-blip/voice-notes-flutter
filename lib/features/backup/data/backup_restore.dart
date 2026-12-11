import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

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
