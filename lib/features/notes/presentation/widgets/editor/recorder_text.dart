import 'package:material_ui/material_ui.dart';

import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';

/// The words the recorder puts on the status line, in the interface language.
@immutable
class RecorderText {
  const RecorderText({
    required this.permissionOff,
    required this.recordingNow,
    required this.notStarted,
    required this.notStartedWith,
    required this.recordFileFailed,
    required this.notCapturing,
    required this.tooShort,
    required this.clipSavedStatus,
    required this.clipSavedMessage,
  });

  factory RecorderText.of(AppLocalizations l10n) => RecorderText(
        permissionOff: l10n.micPermissionOff,
        recordingNow: l10n.recordingNow,
        notStarted: l10n.recorderNotStarted,
        notStartedWith: l10n.recorderNotStartedWhy,
        recordFileFailed: l10n.recordFileFailed,
        notCapturing: l10n.recorderNotCapturing,
        tooShort: l10n.tooShort,
        clipSavedStatus: l10n.clipSavedStatus,
        clipSavedMessage: l10n.clipSavedMessage,
      );

  final String permissionOff;
  final String recordingNow;
  final String notStarted;
  final String Function(String why) notStartedWith;
  final String Function(String error) recordFileFailed;
  final String notCapturing;
  final String tooShort;
  final String clipSavedStatus;
  final String clipSavedMessage;
}
