import 'package:voicenotesflutter/core/localization/generated/app_localizations.dart';

/// The languages offered for recognition. `id` is the BCP-47 tag handed to the
/// Android recogniser; `short` is what the chip in the editor shows.
///
/// The spoken name is the user's language, not the phone's: an Arabic speaker
/// looking for the Egyptian model should not have to read "Arabic (Egypt)".
class RecognitionLanguage {
  const RecognitionLanguage(this.id, this.short);

  final String id;
  final String short;

  static const List<RecognitionLanguage> all = <RecognitionLanguage>[
    RecognitionLanguage('ar-EG', 'AR-EG'),
    RecognitionLanguage('ar-SA', 'AR-SA'),
    RecognitionLanguage('en-US', 'EN-US'),
    RecognitionLanguage('en-GB', 'EN-GB'),
  ];

  String label(AppLocalizations l10n) => switch (id) {
        'ar-EG' => l10n.langArEg,
        'ar-SA' => l10n.langArSa,
        'en-GB' => l10n.langEnGb,
        _ => l10n.langEnUs,
      };

  static RecognitionLanguage byId(String id) => all.firstWhere(
        (language) => language.id == id,
        orElse: () => all.first,
      );
}
