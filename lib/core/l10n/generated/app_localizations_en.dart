// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get problemUnavailable =>
      'This phone has no speech service, so dictation cannot run here. Typing and recording still work.';

  @override
  String get problemPermission =>
      'Microphone permission is off. Allow it in Android settings, then try again.';

  @override
  String get problemNetwork =>
      'The recogniser needs a network for this language and could not reach one.';

  @override
  String get problemAudio =>
      'The microphone is busy or was taken by another app.';

  @override
  String get problemBusy =>
      'The recogniser is still busy with the last session. Try again in a moment.';

  @override
  String get problemSession =>
      'The speech session dropped. Tap the mic to start again.';

  @override
  String get problemLanguage =>
      'The recogniser does not have this language installed.';

  @override
  String get problemServer =>
      'The speech service refused the request. Try again.';

  @override
  String get problemOther => 'Dictation stopped.';

  @override
  String get appTitle => 'Quvlox Notes';

  @override
  String get newNote => 'New note';

  @override
  String get newNoteHere => 'New note here';

  @override
  String get settings => 'Settings';

  @override
  String get collectionMenuTooltip => 'Rename or delete this collection';

  @override
  String get newCollection => 'New collection';

  @override
  String get newCollectionTooltip => 'New collection';

  @override
  String get allLabel => 'All';

  @override
  String get noCollection => 'No collection';

  @override
  String notesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
      zero: 'No notes',
    );
    return '$_temp0';
  }

  @override
  String notesCountReadout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count NOTES',
      one: '1 NOTE',
      zero: 'NO NOTES',
    );
    return '$_temp0';
  }

  @override
  String get searchNotes => 'Search notes';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get sectionPinned => 'Pinned';

  @override
  String get sectionAllNotes => 'All notes';

  @override
  String get sectionNotes => 'Notes';

  @override
  String get sectionPinnedResults => 'Pinned results';

  @override
  String get sectionResults => 'Results';

  @override
  String get sectionToday => 'Today';

  @override
  String get sectionThisWeek => 'This week';

  @override
  String get sectionThisMonth => 'This month';

  @override
  String get sectionOlder => 'Earlier';

  @override
  String get sectionOtherResults => 'Other results';

  @override
  String get emptyTitle => 'No notes yet';

  @override
  String get emptyBody =>
      'Start one, then hold the mic and speak. Typing works too.';

  @override
  String noResultsTitle(String query) {
    return 'Nothing matches \"$query\"';
  }

  @override
  String get noResultsBody => 'Try another word, or clear the search.';

  @override
  String get emptyCollectionBody =>
      'Nothing in this collection yet. A new note lands here.';

  @override
  String get emptyUnfiledTitle => 'Every note has a home';

  @override
  String get emptyUnfiledBody =>
      'Notes you move out of a collection show up here.';

  @override
  String get editorNothingOpen => 'Nothing open';

  @override
  String get editorPlaceholderBody =>
      'Pick a note from the list, or start a new one.';

  @override
  String get emptyLabel => 'EMPTY';

  @override
  String get nothingFoundLabel => 'NO MATCH';

  @override
  String get untitled => 'Untitled';

  @override
  String get emptyNote => 'Empty note';

  @override
  String get yesterday => 'Yesterday';

  @override
  String clipsBadge(int count) {
    return '$count×';
  }

  @override
  String get errorLabel => 'ERROR';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get create => 'Create';

  @override
  String get save => 'Save';

  @override
  String get rename => 'Rename';

  @override
  String get delete => 'Delete';

  @override
  String get deleteCollection => 'Delete collection';

  @override
  String get nameHint => 'Name';

  @override
  String get renameCollectionTitle => 'Rename collection';

  @override
  String deleteCollectionTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get deleteCollectionEmptyBody =>
      'The collection is empty. Nothing else changes.';

  @override
  String deleteCollectionCountBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Its $count notes stay and move to No collection. No note is deleted.',
      one: 'Its 1 note stays and moves to No collection. No note is deleted.',
    );
    return '$_temp0';
  }

  @override
  String get moveToCollection => 'Move to collection';

  @override
  String get newCollectionEllipsis => 'New collection…';

  @override
  String get backupTitle => 'Backing up';

  @override
  String get backupChecking => 'Checking voice clips';

  @override
  String get backupPacking => 'Packing voice clips';

  @override
  String get backupUnpacking => 'Unpacking voice clips';

  @override
  String get audioMissing => 'The audio file is missing from this phone.';

  @override
  String get audioEmpty =>
      'The audio file is empty, so there is nothing to play.';

  @override
  String audioUnreadable(String error) {
    return 'The audio file could not be read: $error';
  }

  @override
  String get restoreTitle => 'Restoring';

  @override
  String get backupCancelled => 'Backup cancelled';

  @override
  String get restoreCancelled => 'Restore cancelled';

  @override
  String get nothingNew => 'Nothing new in that backup';

  @override
  String get notABackup => 'That file is not a notes backup';

  @override
  String backupFailed(String error) {
    return 'Backup failed: $error';
  }

  @override
  String restoreFailed(String error) {
    return 'Restore failed: $error';
  }

  @override
  String get backupNoClips => 'All notes; there were no voice clips to pack.';

  @override
  String backupClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All notes and $count voice clips.',
      one: 'All notes and 1 voice clip.',
    );
    return '$_temp0';
  }

  @override
  String backupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips were left out: their audio is not on this phone.',
      one: '1 clip was left out: their audio is not on this phone.',
    );
    return '$_temp0';
  }

  @override
  String backupSavedAs(String name, String size, String clips, String missing) {
    return 'Backup saved as $name ($size). $clips$missing';
  }

  @override
  String restoredHead(String parts) {
    return 'Restored $parts';
  }

  @override
  String restoreNotesPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String restoreClipsPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voice clips',
      one: '1 voice clip',
    );
    return '$_temp0';
  }

  @override
  String andJoin(String a, String b) {
    return '$a and $b';
  }

  @override
  String restoredLegacy(String head) {
    return '$head. That backup was made before audio was kept in it, so it has no voice clips.';
  }

  @override
  String restoredSkipped(String head, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips were missing from the file.',
      one: '1 clip was missing from the file.',
    );
    return '$head. $_temp0';
  }

  @override
  String get editorTitleHint => 'Title';

  @override
  String get editorBodyHint => 'Type here, or hold the mic and speak.';

  @override
  String get tooltipAllNotes => 'All notes';

  @override
  String get tooltipMove => 'Move to collection';

  @override
  String get tooltipUnpin => 'Unpin';

  @override
  String get tooltipPin => 'Pin to top';

  @override
  String get tooltipCopy => 'Copy note';

  @override
  String get tooltipDeleteNote => 'Delete note';

  @override
  String get saved => 'Saved';

  @override
  String get deleteNoteTitle => 'Delete this note?';

  @override
  String get deleteNoteBody =>
      'It will be removed from this phone. This cannot be undone.';

  @override
  String deleteNoteConfirm(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete \"$name\" and its $count clips?',
      one: 'Delete \"$name\" and its 1 clip?',
      zero: 'Delete \"$name\"?',
    );
    return '$_temp0';
  }

  @override
  String get noteEmpty => 'This note is empty';

  @override
  String get copied => 'Copied to clipboard';

  @override
  String get listening => 'Listening. Speak now.';

  @override
  String get stoppedNothingHeard => 'Stopped — nothing was heard.';

  @override
  String get clipStoppedAway =>
      'Recording stopped because the app left the screen.';

  @override
  String get micPermissionOff =>
      'Microphone permission is off. Allow it in Android settings, then try again.';

  @override
  String recordFileFailed(String error) {
    return 'Could not open a file for the recording: $error';
  }

  @override
  String get recorderNotStarted =>
      'The recorder did not start. Close any other app using the microphone, then try again.';

  @override
  String recorderNotStartedWhy(String why) {
    return 'The recorder did not start: $why';
  }

  @override
  String get recorderNotCapturing =>
      'The recorder opened but is not capturing, so nothing was saved. Try again, or close the app that is using the microphone.';

  @override
  String get recordingNow => 'Recording. Tap Stop when you are done.';

  @override
  String get tooShort => 'Too short to keep. Try again and speak for a moment.';

  @override
  String get clipSavedStatus =>
      'Saved in this note. Play it, or transcribe it if you want the words.';

  @override
  String get clipSavedMessage => 'Voice clip saved in this note.';

  @override
  String get preparing => 'Preparing the recording…';

  @override
  String get transcribeTimeout => 'Stopped: the phone did not finish in time.';

  @override
  String transcribeFailed(String error) {
    return 'Transcribing failed: $error';
  }

  @override
  String get keptNote =>
      'Nothing was transcribed. Your recording is still here.';

  @override
  String get transcribedStatus =>
      'Transcribed from the recording. The audio is still here.';

  @override
  String get transcribedMessage =>
      'Transcribed. The recording is still in the note.';

  @override
  String get missingAudioPlay =>
      'The audio file is missing from this phone, so there is nothing to play.';

  @override
  String get couldNotOpen => 'That recording could not be opened.';

  @override
  String get clipDeleted => 'Recording deleted. The note is untouched.';

  @override
  String wordCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count words',
      one: '1 word',
    );
    return '$_temp0';
  }

  @override
  String get panelRecord => 'Record';

  @override
  String clipsReadout(int count) {
    return 'CLIPS ×$count';
  }

  @override
  String moreClips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more',
      one: '1 more',
    );
    return '$_temp0';
  }

  @override
  String clipsSheetTitle(int count) {
    return 'Clips ×$count';
  }

  @override
  String clipIndexLine(int index, String date) {
    return 'Clip $index · $date';
  }

  @override
  String get panelStop => 'Stop';

  @override
  String get panelRecordingNote =>
      'Recording a voice clip. Nothing is being transcribed.';

  @override
  String get panelEmptyHint =>
      'Records sound only. Add the words later with Transcribe.';

  @override
  String get panelOneRecording => '1 recording in this note';

  @override
  String panelManyRecordings(int count) {
    return '$count recordings in this note';
  }

  @override
  String get working => 'Working…';

  @override
  String get transcribe => 'Transcribe';

  @override
  String get transcribedTag => 'Transcribed';

  @override
  String get deleteRecordingTooltip => 'Delete this recording, keep the note';

  @override
  String get playTooltip => 'Play this recording';

  @override
  String get pause => 'Pause';

  @override
  String get missingAudioTooltip => 'The audio file is missing from this phone';

  @override
  String get clipLabelVoice => 'Voice clip';

  @override
  String get clipLabelDictation => 'Dictation';

  @override
  String get micStart => 'Start dictation';

  @override
  String get micLabelIdle => 'Dictate';

  @override
  String get micLabelListening => 'Listening';

  @override
  String get micLabelHearing => 'Hearing the clip';

  @override
  String get transcribeErrorLine =>
      'Couldn\'t transcribe this clip. The audio is still saved.';

  @override
  String get micStop => 'Stop dictation';

  @override
  String get micHint =>
      'Tap to start, tap again to stop, or hold while speaking';

  @override
  String get micHearingClip => 'Transcribing a recording';

  @override
  String get recognitionLanguage => 'Recognition language';

  @override
  String get languageSheetBody =>
      'Handed to the phone’s speech service. Switch it any time.';

  @override
  String languageChipTooltip(String label) {
    return 'Recognition language: $label';
  }

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsNotes => 'Notes';

  @override
  String get backupAction => 'Back up to a file';

  @override
  String get backupSubtitle =>
      'One file with your notes, collections and voice clips (.zip).';

  @override
  String get restoreAction => 'Restore from a file';

  @override
  String get restoreSubtitle =>
      'Brings back notes, collections and voice clips. Older JSON backups still work.';

  @override
  String get settingsStorage =>
      'Notes are stored on this phone, inside the app.';

  @override
  String settingsVersion(String version) {
    return 'Quvlox Notes $version · Flutter';
  }

  @override
  String get speechServiceNote =>
      'Uses the phone’s own speech service. If Egyptian Arabic is not installed on the device, Arabic (MSA) usually is.';

  @override
  String get uiLanguage => 'App language';

  @override
  String get uiSystem => 'Phone language';

  @override
  String get uiEnglish => 'English';

  @override
  String get uiArabic => 'العربية';

  @override
  String get langArEg => 'Arabic (Egypt)';

  @override
  String get langArSa => 'Arabic (MSA)';

  @override
  String get langEnUs => 'English (US)';

  @override
  String get langEnGb => 'English (UK)';

  @override
  String get splashReady => 'READY';

  @override
  String splashVersion(String version) {
    return 'VERSION $version';
  }
}
