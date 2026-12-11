import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

part 'archive_writer.dart';
part 'archive_reader.dart';
part 'archive_format.dart';

/// The container a backup is written in: one ZIP file holding `manifest.json`
/// (the notes, collections and settings, exactly the JSON this app has always
/// written) next to an `audio/` folder with the voice clips those notes point
/// at.
///
/// Writing stores every entry uncompressed. The clips are AAC, which is already
/// compressed, and the manifest is a few kilobytes, so deflating would cost
/// time on the phone and save nothing worth the risk. Reading accepts stored
/// and deflated entries, so an archive that was opened and re-zipped by a file
/// manager on the way to the phone still restores.
///
/// Both directions stream: the writer copies one clip at a time into the
/// archive, and the reader copies one entry at a time out of it, so a backup of
/// a hundred clips never has to sit in memory at once.
class BackupArchiveException implements Exception {
  const BackupArchiveException(this.message);

  final String message;

  @override
  String toString() => message;
}
