/// What came of asking the player for a file.
///
/// [error] is the short line the row shows. [superseded] means a newer request
/// took the player over, so this answer belongs to nobody and must not be
/// allowed to overwrite the newer one's result.
class PlaybackResult {
  const PlaybackResult.ready()
      : error = null,
        superseded = false;

  const PlaybackResult.failed(String this.error) : superseded = false;

  const PlaybackResult.superseded()
      : error = null,
        superseded = true;

  final String? error;
  final bool superseded;

  bool get ok => error == null && !superseded;
}
