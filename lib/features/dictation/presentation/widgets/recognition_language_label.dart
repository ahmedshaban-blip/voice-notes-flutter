import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';
import 'package:voicenotesflutter/features/dictation/domain/entities/recognition_language.dart';

/// The spoken name of a recognition language, in the interface's language.
///
/// It lives in presentation because the words do: the domain keeps the tag the
/// recogniser needs and the short code the chip shows.
extension RecognitionLanguageLabel on RecognitionLanguage {
  String label(AppLocalizations l10n) => switch (id) {
        'ar-EG' => l10n.langArEg,
        'ar-SA' => l10n.langArSa,
        'en-GB' => l10n.langEnGb,
        _ => l10n.langEnUs,
      };
}
