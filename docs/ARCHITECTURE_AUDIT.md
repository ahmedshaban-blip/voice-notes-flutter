# Quvlox Notes — architecture audit

Phase 1 of the migration to the feature-based clean architecture in
`master-prompt-architecture.md`. Everything below was measured on this tree, not
assumed. Nothing has been moved yet.

## Baseline (measured 12 Dec 2026, before any change)

| Check | Result |
| --- | --- |
| `flutter --version` | Flutter 3.50.2, stable, Dart 3.14.2 |
| `flutter pub get` | resolves (9 packages held back by constraints, as before) |
| `flutter analyze` | 5 issues, all `prefer_initializing_formals` info in `recordings/data` and `dictation/data`; no errors, no warnings |
| `flutter test` | 260 tests, all green, ~26 s |
| `dart format` | not applied yet; would rewrite most files (Phase 7, own commit) |
| Size | 124 Dart files in `lib/`, 12,894 lines; 23 test files |
| Platform builds | Android APK built and published by CI (run 48967083758, v2.3.1). No Android SDK on this box, so every APK is verified in CI, never locally. |

No pre-existing failures. Anything that breaks from here is the migration's.

## What the project is

A single-screen Flutter notes app with voice: a list of notes, an editor with
dictation and voice clips, collections, backup/restore to a file, and a settings
sheet. Arabic and English, light and dark, phone and tablet (900px breakpoint).
State is `flutter_bloc` (one `NotesCubit`), storage is a JSON document in the
app's support directory, and the theme is a `ThemeExtension` palette with one
accent.

## Existing structure

```
lib/
  main.dart                      builds FileNotesRepository + NotesCubit, runApp
  app.dart                       MaterialApp, theme, locale, home: NotesPage
  core/
    l10n/ (arb + generated)      localization
    theme/                       colours, metrics, text, theme data
    utils/                       dates, text, transcript
    widgets/                     app_icon_button
  features/
    notes/       data, domain, presentation (cubit, pages, widgets, editor/)
    collections/ domain, presentation
    recordings/  data, domain, presentation
    dictation/   data, domain, presentation
    backup/      data only
    settings/    presentation only
```

Feature folders exist and are already the organising unit. That is the
migration's biggest advantage: the shape is right, the layers inside it are not.

## Features discovered

| Feature | What it owns today | Layers present |
| --- | --- | --- |
| notes | the note entity, the document, the repository, the list/editor cubit, every screen | data, domain, presentation |
| collections | the collection entity, its sheets and chips | domain, presentation (no data) |
| recordings | voice clips: recorder and player wrappers, clip entities, the panel and its rows | data, domain, presentation |
| dictation | speech recognition: the plugin wrapper, problem mapping, the mic, the language sheet | data, domain, presentation |
| backup | zip pack/unpack, the archive format, the service | data (no domain, no presentation of its own) |
| settings | the settings sheet and its pickers | presentation (state lives in `NotesCubit`) |

## Violations found, with the files

### 1. Domain imports Flutter (4 files)

`collections/domain/entities/collection.dart`, `notes/domain/entities/note.dart`,
`recordings/domain/entities/recording.dart` import `package:flutter/foundation.dart`
for `@immutable`; `recordings/domain/repositories/recordings_repository.dart`
imports it for `ChangeNotifier`. The brief requires domain to be pure Dart.

### 2. Presentation imports the data layer (11 imports, 5 files)

- `notes/presentation/cubit/notes_cubit.dart` → `recordings/data/recordings_repository_impl.dart`
- `notes/presentation/pages/notes_page.dart` → `recordings/data/audio_service.dart`,
  `backup/data/backup_service.dart`, `recordings/data/clip_transcriber.dart`,
  `dictation/data/speech_service.dart`, `backup/data/backup_decode.dart`
- `notes/presentation/widgets/editor_pane.dart` → the same three plus
  `dictation/data/speech_problem.dart`
- `notes/presentation/widgets/editor/editor_clip_recorder.dart` → `recordings/data/audio_service.dart`

The cubit holds a concrete `RecordingsRepositoryImpl` type, so the notes feature
is wired to another feature's implementation rather than to a contract.

### 3. No application layer

There is no `app/` tree. `main.dart` constructs the repository and the cubit by
hand, `app.dart` hands optional services down to `NotesPage`, and `NotesPage`
constructs what it was not given (`late final SpeechService _speech = widget.speechService ?? SpeechService()`).
There is no composition root, no router, and no single place where the object
graph is visible.

### 4. Layers named differently from the target tree

| Today | Target |
| --- | --- |
| `core/theme/` | `theme/` (tokens, components, extensions) |
| `core/l10n/` | `core/localization/` |
| `core/widgets/` | `shared/widgets/` |
| `features/*/presentation/pages/` | `features/*/presentation/screens/` |
| `features/*/data/*.dart` (flat) | `data/datasources/`, `data/models/`, `data/repositories/` |

### 5. No use cases, and business rules inside widgets and cubits

`NotesCubit` (1,000+ lines across part files) mixes note editing, collection
membership, recording bookkeeping, settings, import/export and theme/locale
state. `NotesPage` decides how a backup is packed and which sheet to show. A few
real rules live in widgets: which section a note lands in, what a stamp reads
like, how a query is normalised.

### 6. Feature boundaries

`collections` and `settings` are features without their own state: their data
lives inside the notes document and their state inside `NotesCubit`. That is not
a violation of the dependency rules, but it means the migration has to decide,
per feature, whether it gets its own cubit or keeps a public contract into notes.

### 7. What is already right

- No cross-feature imports: no feature reaches into another feature's data or
  presentation. Verified by grep over every feature folder.
- No `core/` file imports a feature, and no theme file does.
- No raw `Color(0x…)` outside `core/theme/`. Every colour, size and radius is a
  token already.
- `flutter_bloc` is the only state mechanism; no `setState` in a cubit, no
  provider mix.
- Entities are immutable, the repository contracts exist for notes and
  recordings, and the JSON format is versioned by shape, not by library.
- 260 tests cover the model, the cubit, the archive format, the UI flows and the
  speech error mapping.

## Risks the migration must respect

1. **The phone's data.** The notes document and the recordings index are on
   disk in a shape the web version also reads. No file name, key or JSON field
   may change.
2. **The published build.** v2.3.1 is installed on his phone, signed with a
   stable debug key. Every phase build has to install over it, so the signing
   config and the applicationId stay exactly as they are.
3. **The visual identity.** The v2 design system landed an hour ago. The theme
   may be reorganised into `theme/` but not re-valued.
4. **One screen.** The app has no routes today. A router has to be added without
   changing what the user sees or how back behaves.
5. **The cubit is the app.** Splitting it is the highest-risk change in the
   migration; it is done last, behind a green test suite, feature by feature.
