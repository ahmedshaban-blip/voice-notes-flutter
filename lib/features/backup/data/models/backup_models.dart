import 'dart:io';


import 'package:flutter/foundation.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/notes/domain/entities/notes_document.dart';
import 'package:voicenotesflutter/features/recordings/domain/entities/recording.dart';
import 'package:voicenotesflutter/features/backup/data/models/backup_decode.dart';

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
