# Voice Notes (Flutter)

A small, offline notes app for Android: hold or tap the mic to dictate, and the
transcript lands in the note at the cursor so you can fix it before saving.
A note can also hold voice clips recorded on their own with the Record button,
each with play/pause, its length, an optional Transcribe, and a delete that
keeps the note. Notes are stored locally and survive a restart.

This is the Flutter rewrite of the earlier web/Capacitor app. Same idea, same
clean look, native Android speech recognition instead of the browser's.

## Toolchain it was written against

| Thing | Version |
| --- | --- |
| Flutter | 3.50.2 (stable) |
| Dart | 3.14.2 |
| Android compileSdk / targetSdk | 36 |
| Android minSdk | 24 (Android 7.0) |
| Java | 17 |
| Gradle | as shipped by the Flutter template |

If you are on an older Flutter, `material_ui` / `cupertino_ui` in `pubspec.yaml`
will not resolve. Flutter 3.50 moved the Material and Cupertino widget libraries
out of `package:flutter/material.dart` into their own packages; the imports in
`lib/` follow that. On an older SDK, replace them with
`package:flutter/material.dart` and drop those two dependencies.

## Packages

| Package | Why |
| --- | --- |
| `material_ui` ^1.12.0 | Material widgets (new home since Flutter 3.50) |
| `cupertino_ui` ^1.1.7 | Cupertino widgets |
| `flutter_localizations` | `GlobalWidgetsLocalizations` for RTL/LTR handling |
| `speech_to_text` ^7.5.0 | Wraps Android `SpeechRecognizer`; no WebView |
| `path_provider` ^2.1.6 | App support directory for `notes.json` |
| `flutter_file_dialog` ^3.3.6 | Backup/restore through the system file picker (SAF) |
| `record` ^7.2.0 | Saves the audio of a voice clip (AAC-LC, mono, 32 kbps) |
| `just_audio` ^0.10.6 | Plays a saved recording back inside the note |
| `file_transcriber.dart` + `FileTranscriber.kt` | Tries `RecognizerIntent.EXTRA_AUDIO_SOURCE` (API 33+) on a saved file; falls back to playing it aloud |
| `intl` ^0.20.3 | Date formatting on the note list |
| `cupertino_icons` ^1.0.8 | Icons |
| `flutter_lints` ^6.0.0 (dev) | Lint set used by `flutter analyze` |

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Output: `build/app/outputs/flutter-apk/app-release.apk`

The APK is signed with the debug key unless you add a keystore, so it sideloads
fine but Play Store will not accept it. Package id is
`com.ahmedshaban.voicenotesflutter`, so it installs next to the older
`com.ahmedshaban.voicenotes` app instead of replacing it. Notes do not move
between the two apps: export a backup from the old app first, then restore it in
this one (both use the same JSON shape).

Smaller builds while testing:

```bash
flutter build apk --debug
flutter build apk --release --target-platform android-arm64   # phone only, ~half the size
```

## What is in here

```
lib/
  main.dart                 app entry, wires the store and controller
  app.dart                  MaterialApp, theme + locale selection
  theme/app_theme.dart      colours and text styles (light + dark)
  models/                   Note, Collection, Recording, NotesDocument,
                            RecognitionLanguage
  data/notes_store.dart     atomic file persistence (temp file + rename)
  data/recordings_repository.dart  recordings.json + the audio/ folder
  state/notes_controller.dart  notes, collections, the open view, autosave,
                            search, sort, settings
  services/speech_service.dart native recogniser wrapper + error mapping
  services/audio_service.dart  recorder (AAC-LC mono) and playback
  services/backup_service.dart  backup/restore: one ZIP with the notes and
                            the audio, through the system picker
  services/backup_archive.dart  the ZIP reader/writer that file is built on
  utils/                    Arabic-aware search normalisation, text direction,
                            transcript insertion at the caret
  screens/notes_page.dart   list + editor, side by side above 900 px
  widgets/                  list pane, collection bar, editor, mic button,
                            language picker, sheets
test/                       unit + widget tests (134 of them)
tool/screenshots/           golden-based screenshots of the real UI
assets/fonts/               IBM Plex Sans Arabic (SIL OFL, licence included)
```

## Features

- Dictation with tap-to-start / tap-to-stop and press-and-hold modes; text is
  inserted at the cursor and the caret is placed after it. Whatever the
  recogniser produced is written down when a listening session ends, whether it
  ended with a final result, on its own after a pause, or because he stopped it,
  so a long dictation keeps every word across the automatic restarts.
- Recognition languages: Arabic (Egypt) `ar-EG`, Arabic (MSA) `ar-SA`,
  English (US) `en-US`, English (UK) `en-GB`. Chosen per session from the mic row.
- Typing, autosave 450 ms after the last keystroke, plus save on note switch.
- Notes list: new, edit, delete (with undo), pin, and search. Search ignores
  Arabic diacritics, tatweel and alef variants (أ إ آ ا), and Arabic-Indic digits.
- Collections (folders): every note sits in at most one collection or in none.
  The row above the list has All notes, every collection with its note count,
  and a bucket for the notes in no collection. Create, rename and delete from
  the row; a new note is created inside the open collection; any note can be
  moved with the folder button in the editor. Deleting a collection never
  deletes a note: its notes move to No collection. Search and the list stay
  inside the open collection.
- The collection row and its sheets follow the app's English chrome, with the
  Arabic half of each label next to the English one (`New collection  ·
  مجموعة جديدة`); collection names typed in Arabic render right-to-left.
- Per-note text direction detected from the content, so a mostly-Arabic note
  reads right-to-left and an English one left-to-right, mixed text included.
- Backup to one `.zip` file and restore from it, through the Android system
  file picker, so it can land in Downloads or Drive. The file holds the notes,
  the collections, the settings and the audio of every voice clip: a fresh
  install can restore the clips and play them again. Restore merges by note id
  and keeps the newer copy of a note, brings collections with it (matched by
  id), and puts back the clips of the notes it kept. Backups written by the
  builds before 1.0.20 (plain JSON, notes only) still restore. A backup made
  now needs 1.0.20 or later to restore, because the older builds only read JSON.
- Dark mode (follows the system by default, switchable in settings).
- Layout: list and editor side by side on wide screens, list then editor on a
  phone. Bottom sheets keep their content above the system navigation bar
  (gesture pill or three buttons) by adding the bottom view inset to their
  padding, and there are golden screenshots for the settings, language and
  move sheets with that inset simulated.

## Tests

```bash
flutter test                                   # 134 tests
flutter test tool/screenshots/screenshots_test.dart --update-goldens
```

Covered: Arabic search normalisation, text-direction detection, transcript
insertion at the caret, autosave and pin ordering, JSON backup round trip,
widget smoke tests, and the dictation flow against a scripted fake recogniser
(insert at cursor, permission denied surfaced to the user, press-and-hold).

The backup has its own tests (`test/backup_audio_test.dart`,
`test/backup_ui_test.dart`): a backup packs real bytes from the audio folder and
reads them back into an empty one, a restored clip is playable and stays in
`recordings.json`, restoring the same file twice does not double the rows, a
clip whose note is gone is not brought back, a clip whose file is gone is left
out and counted, an old JSON backup (and the web app's plain array) still
restores, a ZIP that is not a backup is refused, and the screen shows the
progress line and then what the file holds.

Collections have their own tests, mostly about not losing notes: a version 1
file (written before collections existed) loads with every note and no
collections; a note pointing at a collection that is not in the file keeps the
note and loses only the reference; a plain-array backup from the web app and an
old `{"notes": [...]}` backup both still restore; a backup written now is still
readable by the older build; deleting a collection moves its notes to No
collection and deletes none of them; import merges collections by id instead of
duplicating them.

Not covered, and worth knowing: there is no emulator or microphone in the
environment this was built in, so the real Android speech service was never
exercised. The dictation path is tested against a fake. Try one dictation on a
device first, and if recognition looks wrong switch the language in the mic row.

## Audio, and what it can and cannot do

Dictation writes words and nothing else: no recorder runs beside the
recogniser, so a dictation never leaves a clip in the note. Only the Record
button keeps audio. A voice clip lands in the app's `audio/` folder, is listed
in `recordings.json`, and the editor shows a strip above the mic row with
play/pause, the duration, **Transcribe**, and a delete that removes the audio
and leaves the note alone.

Builds up to 1.0.18 also kept the audio of every dictation. Those files are
still on the phone and still show their rows; nothing new is written that way.

The honest part:

- Android's `SpeechRecognizer` listens to the microphone. There is no public
  call that says "recognise this file". `RecognizerIntent.EXTRA_AUDIO_SOURCE`
  exists, but the platform docs say outright that a recogniser may ignore it,
  and the Google recogniser is not documented to honour it, so a button built
  on it can silently do nothing.
- Transcribe therefore tries the file first and, when the phone will not read
  it, plays the saved audio out loud while the recogniser listens to the room.
  The words it hears are inserted at the caret. It is real, it works on any
  phone, and the quality depends on the speaker and the room. The status line
  names the route it used.
- The microphone is exclusive on Android, and one microphone is one owner: a
  voice clip stops before dictation starts, and dictation stops before a clip
  is recorded.

The backup carries notes, collections, settings and **the audio of every voice
clip**, in one `.zip` file. The packing streams one clip at a time into the
file, and the restore streams it back out, so a phone with an hour of audio
does not need that hour in memory. A clip whose file has already gone missing
on this phone is left out of the backup, and the app says how many were left
out instead of failing.

The honest part: a backup made before 1.0.20 was JSON and carried no audio at
all, and nothing can bring those clips back once the app was uninstalled. What
the old files still do is restore the notes.

## Stored file format

`notes.json` in the app's support directory, written atomically.

```json
{
  "version": 2,
  "notes": [{"id": "n…", "title": "…", "body": "…", "pin": 0,
             "created": 1700000000000, "updated": 1700000000000,
             "collectionId": "c…"}],
  "collections": [{"id": "c…", "name": "Work", "created": 1700000000000}],
  "settings": {"localeId": "ar-EG", "themeMode": "system"}
}
```

`collectionId` is written only when the note has a collection. A version 1 file
(no `collections`, no `collectionId`) loads as it always did; the migration is
in `NotesDocument.fromJson`, and it runs on every load, so an old file is
upgraded in memory and rewritten on the next save.

## Credits

IBM Plex Sans Arabic is used under the SIL Open Font License; see
`assets/fonts/OFL.txt`.
