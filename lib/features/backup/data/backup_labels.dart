import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';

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
