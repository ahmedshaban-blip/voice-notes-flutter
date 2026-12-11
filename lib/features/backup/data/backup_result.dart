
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
