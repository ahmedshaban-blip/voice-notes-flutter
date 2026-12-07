# Voice Notes (Flutter)

A small, offline notes app for Android: hold or tap the mic to dictate, and the
transcript lands in the note at the cursor so you can fix it before saving.
Notes are stored locally and survive a restart.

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
  models/                   Note, NotesDocument, RecognitionLanguage
  data/notes_store.dart     atomic file persistence (temp file + rename)
  state/notes_controller.dart  notes, autosave debounce, search, sort, settings
  services/speech_service.dart native recogniser wrapper + error mapping
  services/backup_service.dart JSON export/import via the system picker
  utils/                    Arabic-aware search normalisation, text direction,
                            transcript insertion at the caret
  screens/notes_page.dart   list + editor, side by side above 900 px
  widgets/                  list pane, editor, mic button, language picker, sheets
test/                       59 unit + widget tests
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
- Per-note text direction detected from the content, so a mostly-Arabic note
  reads right-to-left and an English one left-to-right, mixed text included.
- Backup to a JSON file and restore from one, through the Android system file
  picker, so it can land in Downloads or Drive. Restore merges by note id and
  keeps the newer copy of a note.
- Dark mode (follows the system by default, switchable in settings).
- Layout: list and editor side by side on wide screens, list then editor on a
  phone.

## Tests

```bash
flutter test                                   # 59 tests
flutter test tool/screenshots/screenshots_test.dart --update-goldens
```

Covered: Arabic search normalisation, text-direction detection, transcript
insertion at the caret, autosave and pin ordering, JSON backup round trip,
widget smoke tests, and the dictation flow against a scripted fake recogniser
(insert at cursor, permission denied surfaced to the user, press-and-hold).

Not covered, and worth knowing: there is no emulator or microphone in the
environment this was built in, so the real Android speech service was never
exercised. The dictation path is tested against a fake. Try one dictation on a
device first, and if recognition looks wrong switch the language in the mic row.

## Credits

IBM Plex Sans Arabic is used under the SIL Open Font License; see
`assets/fonts/OFL.txt`.
