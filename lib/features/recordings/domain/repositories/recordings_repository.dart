import 'package:flutter/foundation.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';

/// Where the recording index and the audio files live. Swappable so tests
/// never touch the filesystem.
abstract interface class RecordingsRepository {
  Future<RecordingsIndex> load();
  Future<void> save(RecordingsIndex index);

  /// Absolute path to write a new recording to.
  Future<String> pathFor(String fileName);

  Future<void> deleteFiles(Iterable<String> fileNames);

  /// File names present on disk, used to clean up after a crash.
  Future<List<String>> listFiles();

  /// Whether the audio behind a recording is still usable, and if not, the
  /// short line the row should show instead of a play button that does
  /// nothing.
  Future<String?> fileProblem(
    String fileName, {
    FileProblemText text = const FileProblemText(),
  });
}

/// The reasons a clip cannot be played, in the language of the interface.
@immutable
class FileProblemText {
  const FileProblemText({
    this.missing = 'The audio file is missing from this phone.',
    this.empty = 'The audio file is empty, so there is nothing to play.',
  });

  factory FileProblemText.of(AppLocalizations l10n) => FileProblemText(
        missing: l10n.audioMissing,
        empty: l10n.audioEmpty,
      );

  final String missing;
  final String empty;

  String unreadable(Object error) => 'The audio file could not be read: $error';
}
