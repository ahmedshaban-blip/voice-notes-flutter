import 'dart:io';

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
