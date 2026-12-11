// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get problemUnavailable =>
      'التليفون ده مفيهوش خدمة كلام، فالديكتيت مش هيشتغل عليه. الكتابة والتسجيل لسه شغالين.';

  @override
  String get problemPermission =>
      'إذن المايك مقفول. افتحه من إعدادات أندرويد وجرّب تاني.';

  @override
  String get problemNetwork => 'المحوّل محتاج نت للغة دي ومش قادر يوصله.';

  @override
  String get problemAudio => 'المايك مشغول أو تطبيق تاني خده.';

  @override
  String get problemBusy =>
      'المحوّل لسه مشغول بالجلسة اللي فاتت. جرّب بعد لحظة.';

  @override
  String get problemSession => 'جلسة الكلام اتقطعت. دوس المايك تاني.';

  @override
  String get problemLanguage => 'اللغة دي مش متثبتة في المحوّل.';

  @override
  String get problemServer => 'خدمة الكلام رفضت الطلب. جرّب تاني.';

  @override
  String get problemOther => 'الديكتيت وقف.';

  @override
  String get appTitle => 'Quvlox Notes';

  @override
  String get newNote => 'مذكرة جديدة';

  @override
  String get newNoteHere => 'مذكرة جديدة هنا';

  @override
  String get settings => 'الإعدادات';

  @override
  String get collectionMenuTooltip => 'غيّر اسم المجموعة أو احذفها';

  @override
  String get newCollection => 'مجموعة جديدة';

  @override
  String get newCollectionTooltip => 'مجموعة جديدة';

  @override
  String get allLabel => 'الكل';

  @override
  String get noCollection => 'بدون';

  @override
  String notesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مذكرة',
      few: '$count مذكرات',
      two: 'مذكرتين',
      one: 'مذكرة واحدة',
      zero: 'مفيش مذكرات',
    );
    return '$_temp0';
  }

  @override
  String notesCountReadout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مذكرة',
      few: '$count مذكرات',
      two: 'مذكرتين',
      one: 'مذكرة',
      zero: 'مفيش مذكرات',
    );
    return '$_temp0';
  }

  @override
  String get searchNotes => 'ابحث في المذكرات';

  @override
  String get clearSearch => 'امسح البحث';

  @override
  String get sectionPinned => 'مثبتة';

  @override
  String get sectionAllNotes => 'كل المذكرات';

  @override
  String get sectionNotes => 'مذكرات';

  @override
  String get sectionPinnedResults => 'نتايج مثبتة';

  @override
  String get sectionResults => 'نتايج';

  @override
  String get sectionToday => 'اليوم';

  @override
  String get sectionThisWeek => 'هذا الأسبوع';

  @override
  String get sectionThisMonth => 'هذا الشهر';

  @override
  String get sectionOlder => 'أقدم';

  @override
  String get sectionOtherResults => 'نتايج تانية';

  @override
  String get emptyTitle => 'مفيش مذكرات لسه';

  @override
  String get emptyBody =>
      'ابدأ واحدة، وبعدين المس المايك واتكلم. الكتابة شغالة كمان.';

  @override
  String noResultsTitle(String query) {
    return 'مفيش حاجة اسمها \"$query\"';
  }

  @override
  String get noResultsBody => 'جرّب كلمة تانية، أو امسح البحث.';

  @override
  String get emptyCollectionBody =>
      'المجموعة دي لسه فاضية. أي مذكرة جديدة بتنزل هنا.';

  @override
  String get emptyUnfiledTitle => 'كل مذكرة عندها مكان';

  @override
  String get emptyUnfiledBody => 'المذكرات اللي تطلع من أي مجموعة بتظهر هنا.';

  @override
  String get editorNothingOpen => 'مفيش مذكرة مفتوحة';

  @override
  String get editorPlaceholderBody =>
      'اختار مذكرة من القايمة، أو ابدأ واحدة جديدة.';

  @override
  String get emptyLabel => 'فاضي';

  @override
  String get nothingFoundLabel => 'مفيش نتيجة';

  @override
  String get untitled => 'بدون عنوان';

  @override
  String get emptyNote => 'مذكرة فاضية';

  @override
  String get yesterday => 'أمس';

  @override
  String clipsBadge(int count) {
    return '$count×';
  }

  @override
  String get errorLabel => 'خطأ';

  @override
  String get retry => 'حاول تاني';

  @override
  String get cancel => 'إلغاء';

  @override
  String get create => 'إنشاء';

  @override
  String get save => 'حفظ';

  @override
  String get rename => 'إعادة تسمية';

  @override
  String get delete => 'احذف';

  @override
  String get deleteCollection => 'احذف المجموعة';

  @override
  String get nameHint => 'الاسم';

  @override
  String get renameCollectionTitle => 'إعادة تسمية المجموعة';

  @override
  String deleteCollectionTitle(String name) {
    return 'أحذف \"$name\"؟';
  }

  @override
  String get deleteCollectionEmptyBody =>
      'المجموعة فاضية. مفيش حاجة تانية هتتغير.';

  @override
  String deleteCollectionCountBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مذكرة هتفضل وتنزل في «بدون». مفيش مذكرة هتتحذف.',
      few: '$count مذكرات هيفضلوا وينزلوا في «بدون». مفيش مذكرة هتتحذف.',
      two: 'المذكرتين اللي فيها هيفضلوا وينزلوا في «بدون». مفيش مذكرة هتتحذف.',
      one: 'المذكرة اللي فيها هتفضل وتنزل في «بدون». مفيش مذكرة هتتحذف.',
      zero: 'مفيش مذكرات فيها.',
    );
    return '$_temp0';
  }

  @override
  String get moveToCollection => 'نقل إلى مجموعة';

  @override
  String get newCollectionEllipsis => 'مجموعة جديدة…';

  @override
  String get backupTitle => 'بنسخ احتياطي';

  @override
  String get backupChecking => 'بنشوف الكليبات الصوتية';

  @override
  String get backupPacking => 'بنضغط الكليبات الصوتية';

  @override
  String get backupUnpacking => 'بنفك الكليبات الصوتية';

  @override
  String get audioMissing => 'ملف الصوت مش على التليفون.';

  @override
  String get audioEmpty => 'ملف الصوت فاضي، فمفيش حاجة تتشغل.';

  @override
  String audioUnreadable(String error) {
    return 'مش قادر أقرا ملف الصوت: $error';
  }

  @override
  String get restoreTitle => 'بنسترجع';

  @override
  String get backupCancelled => 'النسخ الاحتياطي اتلغى';

  @override
  String get restoreCancelled => 'الاسترجاع اتلغى';

  @override
  String get nothingNew => 'مفيش جديد في الملف ده';

  @override
  String get notABackup => 'الملف ده مش نسخة احتياطية للمذكرات';

  @override
  String backupFailed(String error) {
    return 'النسخ الاحتياطي فشل: $error';
  }

  @override
  String restoreFailed(String error) {
    return 'الاسترجاع فشل: $error';
  }

  @override
  String get backupNoClips => 'كل المذكرات؛ مفيش كليبات صوتية تتضغط.';

  @override
  String backupClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'كل المذكرات و$count كليب صوتي.',
      few: 'كل المذكرات و$count كليبات صوتية.',
      two: 'كل المذكرات وكليبين صوت.',
      one: 'كل المذكرات وكليب صوتي واحد.',
    );
    return '$_temp0';
  }

  @override
  String backupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كليب اتساب بره: صوته مش على التليفون.',
      few: '$count كليبات اتسابوا بره: صوتهم مش على التليفون.',
      two: 'كليبين اتسابوا بره: صوتهم مش على التليفون.',
      one: 'كليب واحد اتساب بره: صوته مش على التليفون.',
    );
    return '$_temp0';
  }

  @override
  String backupSavedAs(String name, String size, String clips, String missing) {
    return 'النسخة الاحتياطية اتحفظت باسم $name ($size). $clips$missing';
  }

  @override
  String restoredHead(String parts) {
    return 'اتسترجع $parts';
  }

  @override
  String restoreNotesPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مذكرة',
      few: '$count مذكرات',
      two: 'مذكرتين',
      one: 'مذكرة واحدة',
    );
    return '$_temp0';
  }

  @override
  String restoreClipsPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كليب صوتي',
      few: '$count كليبات صوتية',
      two: 'كليبين صوت',
      one: 'كليب صوتي واحد',
    );
    return '$_temp0';
  }

  @override
  String andJoin(String a, String b) {
    return '$a و$b';
  }

  @override
  String restoredLegacy(String head) {
    return '$head. النسخة دي اتعملت قبل ما الصوت يتخزن فيها، فمفيش كليبات صوتية.';
  }

  @override
  String restoredSkipped(String head, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كليب كان ناقص من الملف.',
      few: '$count كليبات كانت ناقصة من الملف.',
      two: 'كليبين كانوا ناقصين من الملف.',
      one: 'كليب واحد كان ناقص من الملف.',
    );
    return '$head. $_temp0';
  }

  @override
  String get editorTitleHint => 'العنوان';

  @override
  String get editorBodyHint => 'اكتب هنا، أو المس المايك واتكلم.';

  @override
  String get tooltipAllNotes => 'كل المذكرات';

  @override
  String get tooltipMove => 'نقل إلى مجموعة';

  @override
  String get tooltipUnpin => 'شيل التثبيت';

  @override
  String get tooltipPin => 'ثبّت في الأول';

  @override
  String get tooltipCopy => 'انسخ المذكرة';

  @override
  String get tooltipDeleteNote => 'احذف المذكرة';

  @override
  String get saved => 'محفوظ';

  @override
  String get deleteNoteTitle => 'أحذف المذكرة دي؟';

  @override
  String get deleteNoteBody => 'هتتشال من التليفون ده. مفيش رجوع بعد كده.';

  @override
  String deleteNoteConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أحذف \"$name\" و$count كليب؟',
      few: 'أحذف \"$name\" و$count كليبات؟',
      two: 'أحذف \"$name\" والكليبين؟',
      one: 'أحذف \"$name\" والكليب بتاعه؟',
      zero: 'أحذف \"$name\"؟',
    );
    return '$_temp0';
  }

  @override
  String get noteEmpty => 'المذكرة دي فاضية';

  @override
  String get copied => 'اتنسخت';

  @override
  String get listening => 'بيسمع دلوقتي. اتكلم.';

  @override
  String get stoppedNothingHeard => 'وقف — مسمعش حاجة.';

  @override
  String get clipStoppedAway => 'التسجيل وقف لأن التطبيق خرج من الشاشة.';

  @override
  String get micPermissionOff =>
      'إذن المايك مقفول. افتحه من إعدادات أندرويد وجرّب تاني.';

  @override
  String recordFileFailed(String error) {
    return 'مش قادر أفتح ملف للتسجيل: $error';
  }

  @override
  String get recorderNotStarted =>
      'المسجل مبدأش. اقفل أي تطبيق تاني شغال على المايك وجرّب تاني.';

  @override
  String recorderNotStartedWhy(String why) {
    return 'المسجل مبدأش: $why';
  }

  @override
  String get recorderNotCapturing =>
      'المسجل فتح بس مش بيسجل، فمفيش حاجة اتحفظت. جرّب تاني، أو اقفل التطبيق اللي شغال على المايك.';

  @override
  String get recordingNow => 'بنسجل. دوس إيقاف لما تخلص.';

  @override
  String get tooShort => 'قصير أوي عشان يتساب. جرّب تاني واتكلم لحظة.';

  @override
  String get clipSavedStatus =>
      'اتحفظ في المذكرة. شغّله، أو حوّله لكلام لو عايز الكلمات.';

  @override
  String get clipSavedMessage => 'الكليب الصوتي اتحفظ في المذكرة.';

  @override
  String get preparing => 'بنجهّز التسجيل…';

  @override
  String get transcribeTimeout => 'وقف: التليفون مخلصش في الوقت.';

  @override
  String transcribeFailed(String error) {
    return 'التحويل لكلام فشل: $error';
  }

  @override
  String get keptNote => 'مفيش حاجة اتحولت. التسجيل لسه موجود.';

  @override
  String get transcribedStatus => 'اتحوّل من التسجيل. الصوت لسه موجود.';

  @override
  String get transcribedMessage => 'اتحوّل. التسجيل لسه في المذكرة.';

  @override
  String get missingAudioPlay => 'ملف الصوت مش على التليفون، فمفيش حاجة تتشغل.';

  @override
  String get couldNotOpen => 'التسجيل ده مفتحش.';

  @override
  String get clipDeleted => 'التسجيل اتحذف. المذكرة زي ما هي.';

  @override
  String wordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كلمة',
      few: '$count كلمات',
      two: 'كلمتين',
      one: 'كلمة واحدة',
      zero: 'مفيش كلمات',
    );
    return '$_temp0';
  }

  @override
  String get panelRecord => 'تسجيل';

  @override
  String clipsReadout(int count) {
    return 'كليبات ×$count';
  }

  @override
  String moreClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'و$count غيرهم',
      few: 'و$count غيرهم',
      two: 'واتنين غيرهم',
      one: 'وواحد غيرهم',
    );
    return '$_temp0';
  }

  @override
  String clipsSheetTitle(int count) {
    return 'كليبات ×$count';
  }

  @override
  String clipIndexLine(int index, String date) {
    return 'كليب $index · $date';
  }

  @override
  String get panelStop => 'إيقاف';

  @override
  String get panelRecordingNote => 'بنسجل كليب صوتي. مفيش تحويل لكلام دلوقتي.';

  @override
  String get panelEmptyHint =>
      'بيسجل الصوت بس. ضيف الكلمات بعدين بـ«تحويل لكلام».';

  @override
  String get panelOneRecording => 'تسجيل واحد في المذكرة';

  @override
  String panelManyRecordings(int count) {
    return '$count تسجيلات في المذكرة';
  }

  @override
  String get working => 'بيشتغل…';

  @override
  String get transcribe => 'تحويل لكلام';

  @override
  String get transcribedTag => 'اتحوّل';

  @override
  String get deleteRecordingTooltip => 'احذف التسجيل ده وخلّي المذكرة';

  @override
  String get playTooltip => 'شغّل التسجيل ده';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get missingAudioTooltip => 'ملف الصوت مش على التليفون';

  @override
  String get clipLabelVoice => 'كليب صوتي';

  @override
  String get clipLabelDictation => 'ديكتيت';

  @override
  String get micStart => 'ابدأ الديكتيت';

  @override
  String get micLabelIdle => 'اتكلم';

  @override
  String get micLabelListening => 'بيسمع';

  @override
  String get micLabelHearing => 'بيسمع الكليب';

  @override
  String get transcribeErrorLine =>
      'مش قادر أحوّل الكليب ده لكلام. الصوت لسه محفوظ.';

  @override
  String get micStop => 'وقّف الديكتيت';

  @override
  String get micHint =>
      'دوس عشان تبدأ، دوس تاني عشان توقف، أو المس واستمر وانت بتتكلم';

  @override
  String get micHearingClip => 'بيحوّل تسجيل لكلام';

  @override
  String get recognitionLanguage => 'لغة التحويل';

  @override
  String get languageSheetBody =>
      'بتتسلم لخدمة الكلام في التليفون. غيّرها وقت ما تحب.';

  @override
  String languageChipTooltip(String label) {
    return 'لغة التحويل: $label';
  }

  @override
  String get settingsAppearance => 'المظهر';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'غامق';

  @override
  String get settingsNotes => 'المذكرات';

  @override
  String get backupAction => 'نسخة احتياطية في ملف';

  @override
  String get backupSubtitle =>
      'ملف واحد فيه المذكرات والمجموعات والكليبات الصوتية (.zip).';

  @override
  String get restoreAction => 'استرجاع من ملف';

  @override
  String get restoreSubtitle =>
      'بيرجّع المذكرات والمجموعات والكليبات. نسخ JSON القديمة لسه شغالة.';

  @override
  String get settingsStorage => 'المذكرات متخزنة على التليفون ده، جوه التطبيق.';

  @override
  String settingsVersion(String version) {
    return 'Quvlox Notes $version · Flutter';
  }

  @override
  String get speechServiceNote =>
      'بيستخدم خدمة الكلام بتاعة التليفون. لو المصري مش متثبت، العربي الفصحى عادةً موجود.';

  @override
  String get uiLanguage => 'لغة التطبيق';

  @override
  String get uiSystem => 'لغة التليفون';

  @override
  String get uiEnglish => 'English';

  @override
  String get uiArabic => 'العربية';

  @override
  String get langArEg => 'عربي (مصري)';

  @override
  String get langArSa => 'عربي (فصحى)';

  @override
  String get langEnUs => 'إنجليزي (أمريكا)';

  @override
  String get langEnGb => 'إنجليزي (بريطانيا)';

  @override
  String get splashReady => 'جاهز';

  @override
  String splashVersion(String version) {
    return 'الإصدار $version';
  }
}
