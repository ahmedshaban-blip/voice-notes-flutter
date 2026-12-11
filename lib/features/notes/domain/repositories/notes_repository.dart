import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';

/// Where the notes document lives.
///
/// The presentation layer depends on this contract, never on the file that
/// implements it, so a test can hand the controller a document in memory.
abstract interface class NotesRepository {
  Future<NotesDocument> load();
  Future<void> save(NotesDocument document);
}
