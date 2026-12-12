import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/recordings/domain/repositories/recordings_repository.dart';

/// The words a broken clip shows, in the language of the interface. The strings
/// belong to presentation, so the domain keeps only the shape.
FileProblemText problemTextFor(AppLocalizations l10n) => FileProblemText(
      missing: l10n.audioMissing,
      empty: l10n.audioEmpty,
    );
