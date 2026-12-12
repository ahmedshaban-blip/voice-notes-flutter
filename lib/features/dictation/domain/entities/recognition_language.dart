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

  static RecognitionLanguage byId(String id) => all.firstWhere(
        (language) => language.id == id,
        orElse: () => all.first,
      );
}
