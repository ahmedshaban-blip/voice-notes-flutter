/// The languages offered in the app. `id` is the BCP-47 tag handed to the
/// Android recogniser; `short` is what the chip in the editor shows.
class RecognitionLanguage {
  const RecognitionLanguage(this.id, this.label, this.short);

  final String id;
  final String label;
  final String short;

  static const List<RecognitionLanguage> all = <RecognitionLanguage>[
    RecognitionLanguage('ar-EG', 'Arabic (Egypt)', 'AR-EG'),
    RecognitionLanguage('ar-SA', 'Arabic (MSA)', 'AR-SA'),
    RecognitionLanguage('en-US', 'English (US)', 'EN-US'),
    RecognitionLanguage('en-GB', 'English (UK)', 'EN-GB'),
  ];

  static RecognitionLanguage byId(String id) => all.firstWhere(
        (language) => language.id == id,
        orElse: () => all.first,
      );
}
