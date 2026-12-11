import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @problemUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This phone has no speech service, so dictation cannot run here. Typing and recording still work.'**
  String get problemUnavailable;

  /// No description provided for @problemPermission.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is off. Allow it in Android settings, then try again.'**
  String get problemPermission;

  /// No description provided for @problemNetwork.
  ///
  /// In en, this message translates to:
  /// **'The recogniser needs a network for this language and could not reach one.'**
  String get problemNetwork;

  /// No description provided for @problemAudio.
  ///
  /// In en, this message translates to:
  /// **'The microphone is busy or was taken by another app.'**
  String get problemAudio;

  /// No description provided for @problemBusy.
  ///
  /// In en, this message translates to:
  /// **'The recogniser is still busy with the last session. Try again in a moment.'**
  String get problemBusy;

  /// No description provided for @problemSession.
  ///
  /// In en, this message translates to:
  /// **'The speech session dropped. Tap the mic to start again.'**
  String get problemSession;

  /// No description provided for @problemLanguage.
  ///
  /// In en, this message translates to:
  /// **'The recogniser does not have this language installed.'**
  String get problemLanguage;

  /// No description provided for @problemServer.
  ///
  /// In en, this message translates to:
  /// **'The speech service refused the request. Try again.'**
  String get problemServer;

  /// No description provided for @problemOther.
  ///
  /// In en, this message translates to:
  /// **'Dictation stopped.'**
  String get problemOther;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Quvlox Notes'**
  String get appTitle;

  /// No description provided for @newNote.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get newNote;

  /// No description provided for @newNoteHere.
  ///
  /// In en, this message translates to:
  /// **'New note here'**
  String get newNoteHere;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @collectionMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rename or delete this collection'**
  String get collectionMenuTooltip;

  /// No description provided for @newCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollection;

  /// No description provided for @newCollectionTooltip.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get newCollectionTooltip;

  /// No description provided for @allLabel.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allLabel;

  /// No description provided for @noCollection.
  ///
  /// In en, this message translates to:
  /// **'No collection'**
  String get noCollection;

  /// No description provided for @notesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No notes} =1{1 note} other{{count} notes}}'**
  String notesCount(int count);

  /// No description provided for @notesCountReadout.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{NO NOTES} =1{1 NOTE} other{{count} NOTES}}'**
  String notesCountReadout(int count);

  /// No description provided for @searchNotes.
  ///
  /// In en, this message translates to:
  /// **'Search notes'**
  String get searchNotes;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @sectionPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get sectionPinned;

  /// No description provided for @sectionAllNotes.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get sectionAllNotes;

  /// No description provided for @sectionNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get sectionNotes;

  /// No description provided for @sectionPinnedResults.
  ///
  /// In en, this message translates to:
  /// **'Pinned results'**
  String get sectionPinnedResults;

  /// No description provided for @sectionResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get sectionResults;

  /// No description provided for @sectionToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get sectionToday;

  /// No description provided for @sectionThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get sectionThisWeek;

  /// No description provided for @sectionThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get sectionThisMonth;

  /// No description provided for @sectionOlder.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get sectionOlder;

  /// No description provided for @sectionOtherResults.
  ///
  /// In en, this message translates to:
  /// **'Other results'**
  String get sectionOtherResults;

  /// No description provided for @emptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get emptyTitle;

  /// No description provided for @emptyBody.
  ///
  /// In en, this message translates to:
  /// **'Start one, then hold the mic and speak. Typing works too.'**
  String get emptyBody;

  /// No description provided for @noResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches \"{query}\"'**
  String noResultsTitle(String query);

  /// No description provided for @noResultsBody.
  ///
  /// In en, this message translates to:
  /// **'Try another word, or clear the search.'**
  String get noResultsBody;

  /// No description provided for @emptyCollectionBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing in this collection yet. A new note lands here.'**
  String get emptyCollectionBody;

  /// No description provided for @emptyUnfiledTitle.
  ///
  /// In en, this message translates to:
  /// **'Every note has a home'**
  String get emptyUnfiledTitle;

  /// No description provided for @emptyUnfiledBody.
  ///
  /// In en, this message translates to:
  /// **'Notes you move out of a collection show up here.'**
  String get emptyUnfiledBody;

  /// No description provided for @editorNothingOpen.
  ///
  /// In en, this message translates to:
  /// **'Nothing open'**
  String get editorNothingOpen;

  /// No description provided for @editorPlaceholderBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a note from the list, or start a new one.'**
  String get editorPlaceholderBody;

  /// No description provided for @emptyLabel.
  ///
  /// In en, this message translates to:
  /// **'EMPTY'**
  String get emptyLabel;

  /// No description provided for @nothingFoundLabel.
  ///
  /// In en, this message translates to:
  /// **'NO MATCH'**
  String get nothingFoundLabel;

  /// No description provided for @untitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get untitled;

  /// No description provided for @emptyNote.
  ///
  /// In en, this message translates to:
  /// **'Empty note'**
  String get emptyNote;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @clipsBadge.
  ///
  /// In en, this message translates to:
  /// **'{count}×'**
  String clipsBadge(int count);

  /// No description provided for @errorLabel.
  ///
  /// In en, this message translates to:
  /// **'ERROR'**
  String get errorLabel;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteCollection.
  ///
  /// In en, this message translates to:
  /// **'Delete collection'**
  String get deleteCollection;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameHint;

  /// No description provided for @renameCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename collection'**
  String get renameCollectionTitle;

  /// No description provided for @deleteCollectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String deleteCollectionTitle(String name);

  /// No description provided for @deleteCollectionEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'The collection is empty. Nothing else changes.'**
  String get deleteCollectionEmptyBody;

  /// No description provided for @deleteCollectionCountBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its 1 note stays and moves to No collection. No note is deleted.} other{Its {count} notes stay and move to No collection. No note is deleted.}}'**
  String deleteCollectionCountBody(int count);

  /// No description provided for @moveToCollection.
  ///
  /// In en, this message translates to:
  /// **'Move to collection'**
  String get moveToCollection;

  /// No description provided for @newCollectionEllipsis.
  ///
  /// In en, this message translates to:
  /// **'New collection…'**
  String get newCollectionEllipsis;

  /// No description provided for @backupTitle.
  ///
  /// In en, this message translates to:
  /// **'Backing up'**
  String get backupTitle;

  /// No description provided for @backupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking voice clips'**
  String get backupChecking;

  /// No description provided for @backupPacking.
  ///
  /// In en, this message translates to:
  /// **'Packing voice clips'**
  String get backupPacking;

  /// No description provided for @backupUnpacking.
  ///
  /// In en, this message translates to:
  /// **'Unpacking voice clips'**
  String get backupUnpacking;

  /// No description provided for @audioMissing.
  ///
  /// In en, this message translates to:
  /// **'The audio file is missing from this phone.'**
  String get audioMissing;

  /// No description provided for @audioEmpty.
  ///
  /// In en, this message translates to:
  /// **'The audio file is empty, so there is nothing to play.'**
  String get audioEmpty;

  /// No description provided for @audioUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The audio file could not be read: {error}'**
  String audioUnreadable(String error);

  /// No description provided for @restoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restoring'**
  String get restoreTitle;

  /// No description provided for @backupCancelled.
  ///
  /// In en, this message translates to:
  /// **'Backup cancelled'**
  String get backupCancelled;

  /// No description provided for @restoreCancelled.
  ///
  /// In en, this message translates to:
  /// **'Restore cancelled'**
  String get restoreCancelled;

  /// No description provided for @nothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new in that backup'**
  String get nothingNew;

  /// No description provided for @notABackup.
  ///
  /// In en, this message translates to:
  /// **'That file is not a notes backup'**
  String get notABackup;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupFailed(String error);

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String restoreFailed(String error);

  /// No description provided for @backupNoClips.
  ///
  /// In en, this message translates to:
  /// **'All notes; there were no voice clips to pack.'**
  String get backupNoClips;

  /// No description provided for @backupClips.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{All notes and 1 voice clip.} other{All notes and {count} voice clips.}}'**
  String backupClips(int count);

  /// No description provided for @backupMissing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 clip was left out: their audio is not on this phone.} other{{count} clips were left out: their audio is not on this phone.}}'**
  String backupMissing(int count);

  /// No description provided for @backupSavedAs.
  ///
  /// In en, this message translates to:
  /// **'Backup saved as {name} ({size}). {clips}{missing}'**
  String backupSavedAs(String name, String size, String clips, String missing);

  /// No description provided for @restoredHead.
  ///
  /// In en, this message translates to:
  /// **'Restored {parts}'**
  String restoredHead(String parts);

  /// No description provided for @restoreNotesPart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String restoreNotesPart(int count);

  /// No description provided for @restoreClipsPart.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 voice clip} other{{count} voice clips}}'**
  String restoreClipsPart(int count);

  /// No description provided for @andJoin.
  ///
  /// In en, this message translates to:
  /// **'{a} and {b}'**
  String andJoin(String a, String b);

  /// No description provided for @restoredLegacy.
  ///
  /// In en, this message translates to:
  /// **'{head}. That backup was made before audio was kept in it, so it has no voice clips.'**
  String restoredLegacy(String head);

  /// No description provided for @restoredSkipped.
  ///
  /// In en, this message translates to:
  /// **'{head}. {count, plural, =1{1 clip was missing from the file.} other{{count} clips were missing from the file.}}'**
  String restoredSkipped(String head, int count);

  /// No description provided for @editorTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get editorTitleHint;

  /// No description provided for @editorBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Type here, or hold the mic and speak.'**
  String get editorBodyHint;

  /// No description provided for @tooltipAllNotes.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get tooltipAllNotes;

  /// No description provided for @tooltipMove.
  ///
  /// In en, this message translates to:
  /// **'Move to collection'**
  String get tooltipMove;

  /// No description provided for @tooltipUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get tooltipUnpin;

  /// No description provided for @tooltipPin.
  ///
  /// In en, this message translates to:
  /// **'Pin to top'**
  String get tooltipPin;

  /// No description provided for @tooltipCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy note'**
  String get tooltipCopy;

  /// No description provided for @tooltipDeleteNote.
  ///
  /// In en, this message translates to:
  /// **'Delete note'**
  String get tooltipDeleteNote;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @deleteNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this note?'**
  String get deleteNoteTitle;

  /// No description provided for @deleteNoteBody.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from this phone. This cannot be undone.'**
  String get deleteNoteBody;

  /// No description provided for @deleteNoteConfirm.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Delete \"{name}\"?} =1{Delete \"{name}\" and its 1 clip?} other{Delete \"{name}\" and its {count} clips?}}'**
  String deleteNoteConfirm(String name, int count);

  /// No description provided for @noteEmpty.
  ///
  /// In en, this message translates to:
  /// **'This note is empty'**
  String get noteEmpty;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copied;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening. Speak now.'**
  String get listening;

  /// No description provided for @stoppedNothingHeard.
  ///
  /// In en, this message translates to:
  /// **'Stopped — nothing was heard.'**
  String get stoppedNothingHeard;

  /// No description provided for @clipStoppedAway.
  ///
  /// In en, this message translates to:
  /// **'Recording stopped because the app left the screen.'**
  String get clipStoppedAway;

  /// No description provided for @micPermissionOff.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is off. Allow it in Android settings, then try again.'**
  String get micPermissionOff;

  /// No description provided for @recordFileFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open a file for the recording: {error}'**
  String recordFileFailed(String error);

  /// No description provided for @recorderNotStarted.
  ///
  /// In en, this message translates to:
  /// **'The recorder did not start. Close any other app using the microphone, then try again.'**
  String get recorderNotStarted;

  /// No description provided for @recorderNotStartedWhy.
  ///
  /// In en, this message translates to:
  /// **'The recorder did not start: {why}'**
  String recorderNotStartedWhy(String why);

  /// No description provided for @recorderNotCapturing.
  ///
  /// In en, this message translates to:
  /// **'The recorder opened but is not capturing, so nothing was saved. Try again, or close the app that is using the microphone.'**
  String get recorderNotCapturing;

  /// No description provided for @recordingNow.
  ///
  /// In en, this message translates to:
  /// **'Recording. Tap Stop when you are done.'**
  String get recordingNow;

  /// No description provided for @tooShort.
  ///
  /// In en, this message translates to:
  /// **'Too short to keep. Try again and speak for a moment.'**
  String get tooShort;

  /// No description provided for @clipSavedStatus.
  ///
  /// In en, this message translates to:
  /// **'Saved in this note. Play it, or transcribe it if you want the words.'**
  String get clipSavedStatus;

  /// No description provided for @clipSavedMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice clip saved in this note.'**
  String get clipSavedMessage;

  /// No description provided for @preparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the recording…'**
  String get preparing;

  /// No description provided for @transcribeTimeout.
  ///
  /// In en, this message translates to:
  /// **'Stopped: the phone did not finish in time.'**
  String get transcribeTimeout;

  /// No description provided for @transcribeFailed.
  ///
  /// In en, this message translates to:
  /// **'Transcribing failed: {error}'**
  String transcribeFailed(String error);

  /// No description provided for @keptNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing was transcribed. Your recording is still here.'**
  String get keptNote;

  /// No description provided for @transcribedStatus.
  ///
  /// In en, this message translates to:
  /// **'Transcribed from the recording. The audio is still here.'**
  String get transcribedStatus;

  /// No description provided for @transcribedMessage.
  ///
  /// In en, this message translates to:
  /// **'Transcribed. The recording is still in the note.'**
  String get transcribedMessage;

  /// No description provided for @missingAudioPlay.
  ///
  /// In en, this message translates to:
  /// **'The audio file is missing from this phone, so there is nothing to play.'**
  String get missingAudioPlay;

  /// No description provided for @couldNotOpen.
  ///
  /// In en, this message translates to:
  /// **'That recording could not be opened.'**
  String get couldNotOpen;

  /// No description provided for @clipDeleted.
  ///
  /// In en, this message translates to:
  /// **'Recording deleted. The note is untouched.'**
  String get clipDeleted;

  /// No description provided for @wordCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 word} other{{count} words}}'**
  String wordCount(int count);

  /// No description provided for @panelRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get panelRecord;

  /// No description provided for @clipsReadout.
  ///
  /// In en, this message translates to:
  /// **'CLIPS ×{count}'**
  String clipsReadout(int count);

  /// No description provided for @moreClips.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more} other{{count} more}}'**
  String moreClips(int count);

  /// No description provided for @clipsSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Clips ×{count}'**
  String clipsSheetTitle(int count);

  /// No description provided for @clipIndexLine.
  ///
  /// In en, this message translates to:
  /// **'Clip {index} · {date}'**
  String clipIndexLine(int index, String date);

  /// No description provided for @panelStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get panelStop;

  /// No description provided for @panelRecordingNote.
  ///
  /// In en, this message translates to:
  /// **'Recording a voice clip. Nothing is being transcribed.'**
  String get panelRecordingNote;

  /// No description provided for @panelEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Records sound only. Add the words later with Transcribe.'**
  String get panelEmptyHint;

  /// No description provided for @panelOneRecording.
  ///
  /// In en, this message translates to:
  /// **'1 recording in this note'**
  String get panelOneRecording;

  /// No description provided for @panelManyRecordings.
  ///
  /// In en, this message translates to:
  /// **'{count} recordings in this note'**
  String panelManyRecordings(int count);

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get working;

  /// No description provided for @transcribe.
  ///
  /// In en, this message translates to:
  /// **'Transcribe'**
  String get transcribe;

  /// No description provided for @transcribedTag.
  ///
  /// In en, this message translates to:
  /// **'Transcribed'**
  String get transcribedTag;

  /// No description provided for @deleteRecordingTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete this recording, keep the note'**
  String get deleteRecordingTooltip;

  /// No description provided for @playTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play this recording'**
  String get playTooltip;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @missingAudioTooltip.
  ///
  /// In en, this message translates to:
  /// **'The audio file is missing from this phone'**
  String get missingAudioTooltip;

  /// No description provided for @clipLabelVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice clip'**
  String get clipLabelVoice;

  /// No description provided for @clipLabelDictation.
  ///
  /// In en, this message translates to:
  /// **'Dictation'**
  String get clipLabelDictation;

  /// No description provided for @micStart.
  ///
  /// In en, this message translates to:
  /// **'Start dictation'**
  String get micStart;

  /// No description provided for @micLabelIdle.
  ///
  /// In en, this message translates to:
  /// **'Dictate'**
  String get micLabelIdle;

  /// No description provided for @micLabelListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get micLabelListening;

  /// No description provided for @micLabelHearing.
  ///
  /// In en, this message translates to:
  /// **'Hearing the clip'**
  String get micLabelHearing;

  /// No description provided for @transcribeErrorLine.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t transcribe this clip. The audio is still saved.'**
  String get transcribeErrorLine;

  /// No description provided for @micStop.
  ///
  /// In en, this message translates to:
  /// **'Stop dictation'**
  String get micStop;

  /// No description provided for @micHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to start, tap again to stop, or hold while speaking'**
  String get micHint;

  /// No description provided for @micHearingClip.
  ///
  /// In en, this message translates to:
  /// **'Transcribing a recording'**
  String get micHearingClip;

  /// No description provided for @recognitionLanguage.
  ///
  /// In en, this message translates to:
  /// **'Recognition language'**
  String get recognitionLanguage;

  /// No description provided for @languageSheetBody.
  ///
  /// In en, this message translates to:
  /// **'Handed to the phone’s speech service. Switch it any time.'**
  String get languageSheetBody;

  /// No description provided for @languageChipTooltip.
  ///
  /// In en, this message translates to:
  /// **'Recognition language: {label}'**
  String languageChipTooltip(String label);

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @settingsNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get settingsNotes;

  /// No description provided for @backupAction.
  ///
  /// In en, this message translates to:
  /// **'Back up to a file'**
  String get backupAction;

  /// No description provided for @backupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One file with your notes, collections and voice clips (.zip).'**
  String get backupSubtitle;

  /// No description provided for @restoreAction.
  ///
  /// In en, this message translates to:
  /// **'Restore from a file'**
  String get restoreAction;

  /// No description provided for @restoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Brings back notes, collections and voice clips. Older JSON backups still work.'**
  String get restoreSubtitle;

  /// No description provided for @settingsStorage.
  ///
  /// In en, this message translates to:
  /// **'Notes are stored on this phone, inside the app.'**
  String get settingsStorage;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Quvlox Notes {version} · Flutter'**
  String settingsVersion(String version);

  /// No description provided for @speechServiceNote.
  ///
  /// In en, this message translates to:
  /// **'Uses the phone’s own speech service. If Egyptian Arabic is not installed on the device, Arabic (MSA) usually is.'**
  String get speechServiceNote;

  /// No description provided for @uiLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get uiLanguage;

  /// No description provided for @uiSystem.
  ///
  /// In en, this message translates to:
  /// **'Phone language'**
  String get uiSystem;

  /// No description provided for @uiEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get uiEnglish;

  /// No description provided for @uiArabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get uiArabic;

  /// No description provided for @langArEg.
  ///
  /// In en, this message translates to:
  /// **'Arabic (Egypt)'**
  String get langArEg;

  /// No description provided for @langArSa.
  ///
  /// In en, this message translates to:
  /// **'Arabic (MSA)'**
  String get langArSa;

  /// No description provided for @langEnUs.
  ///
  /// In en, this message translates to:
  /// **'English (US)'**
  String get langEnUs;

  /// No description provided for @langEnGb.
  ///
  /// In en, this message translates to:
  /// **'English (UK)'**
  String get langEnGb;

  /// No description provided for @splashReady.
  ///
  /// In en, this message translates to:
  /// **'READY'**
  String get splashReady;

  /// No description provided for @splashVersion.
  ///
  /// In en, this message translates to:
  /// **'VERSION {version}'**
  String splashVersion(String version);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
