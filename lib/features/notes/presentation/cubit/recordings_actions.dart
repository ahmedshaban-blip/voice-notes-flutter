part of 'notes_cubit.dart';

mixin _RecordingsActions on Cubit<NotesState>, _Selectors {
  /// Adds a finished recording to the index and writes it down straight away:
  /// a crash right after a dictation must not orphan the audio.
  Future<void> addRecording(Recording recording) async {
    emit(
      state.copyWith(recordings: <Recording>[...state.recordings, recording]),
    );
    await recordingsRepository.save(
      RecordingsIndex(recordings: state.recordings),
    );
  }

  Future<void> removeRecording(String id) async {
    final mine = state.recordings
        .where((r) => r.id == id)
        .toList(growable: false);
    if (mine.isEmpty) return;
    emit(
      state.copyWith(
        recordings: state.recordings
            .where((r) => r.id != id)
            .toList(growable: false),
      ),
    );
    await recordingsRepository.deleteFiles(mine.map((r) => r.fileName));
    await recordingsRepository.save(
      RecordingsIndex(recordings: state.recordings),
    );
  }

  Future<void> _dropRecordingFiles(List<Recording> gone) async {
    await recordingsRepository.deleteFiles(gone.map((r) => r.fileName));
    await recordingsRepository.save(
      RecordingsIndex(recordings: state.recordings),
    );
  }

  /// The recordings index as it is on disk, so a backup can pack it with the
  /// notes.
  RecordingsIndex get recordingsIndex =>
      RecordingsIndex(recordings: state.recordings);

  /// Adds the clips a restore brought back. A clip is kept only when its note
  /// is here, and a clip already in the index (or a file already listed) is
  /// skipped, so restoring the same file twice does not double the rows.
  Future<int> importRecordings(Iterable<Recording> incoming) async {
    final knownIds = state.recordings.map((r) => r.id).toSet();
    final knownFiles = state.recordings.map((r) => r.fileName).toSet();
    final noteIds = state.notes.map((n) => n.id).toSet();
    final added = <Recording>[];
    for (final recording in incoming) {
      if (!noteIds.contains(recording.noteId)) continue;
      if (!knownIds.add(recording.id)) continue;
      if (!knownFiles.add(recording.fileName)) continue;
      added.add(recording);
    }
    if (added.isEmpty) return 0;
    emit(
      state.copyWith(recordings: <Recording>[...state.recordings, ...added]),
    );
    await recordingsRepository.save(
      RecordingsIndex(recordings: state.recordings),
    );
    return added.length;
  }
}
