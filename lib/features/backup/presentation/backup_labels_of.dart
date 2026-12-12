import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/backup/domain/entities/backup_labels.dart';

/// The three progress words in the phone's language.
///
/// The value itself is a domain entity, because the service reports progress
/// with it; the translation stays in the presentation layer, because the
/// domain may not read the generated localizations.
BackupLabels backupLabelsFor(AppLocalizations l10n) => BackupLabels(
      checking: l10n.backupChecking,
      packing: l10n.backupPacking,
      unpacking: l10n.backupUnpacking,
    );
