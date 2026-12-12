# Quvlox Notes — migration plan

Target: the feature-based clean architecture in `master-prompt-architecture.md`,
reached in phases, each one committed and built so the app can be installed and
tested at every boundary. Nothing is removed unless `flutter analyze` and
`flutter test` are green.

## Rules this migration is under

- The published build must keep installing over itself: same applicationId,
  same signing, same package. The workflow that builds the APK is untouched.
- The notes document and the recordings index on disk keep their exact names,
  keys and JSON shape. A migration that needs a new field writes it beside the
  old one, never instead of it.
- The v2 visual identity is preserved. `theme/` is a reorganisation of the
  tokens, not a re-valuation of them.
- Every phase ends with: `flutter analyze` no worse than baseline (5 pre-existing
  infos), `flutter test` green, a build pushed, and a report to main.

## Decisions taken, with reasons

1. **go_router for navigation.** The app has one screen and modal sheets, so the
   router carries one route, `/`, that builds the shell, plus the modal entry
   points moved behind `app/router/`. Deep links and redirects have nothing to
   express yet; the router is wired so that adding a second screen is a route,
   not a rewrite. Behaviour stays byte-identical: same widget, same back.
2. **get_it as the composition root.** `configureDependencies()` in
   `app/di/dependency_injection.dart` registers, in order: storage, platform
   services (audio, speech, transcriber), data sources, repositories, use cases,
   cubits. Widgets receive what they need through constructors from the root;
   no service locator call inside a cubit, a use case or a widget body. The
   existing constructor parameters stay, defaulting to the registered instance,
   so every test that builds its own fakes keeps working.
3. **No freezed, no injectable.** They would add code generation and a build
   step to a project that has neither. The state classes are already immutable
   and hand-written, which the brief allows ("when beneficial").
4. **mocktail and bloc_test: not added yet.** The existing tests use hand-written
   fakes that are already smaller than a mock would be. New tests for use cases
   will follow the same pattern. If a phase genuinely needs a mock, that is the
   moment to add mocktail, and it will be reported.
5. **`collections` and `settings` get contracts, not their own cubits (for now).**
   Their data lives in the notes document. The migration gives them domain
   contracts (`CollectionRepository`, `SettingsRepository`) implemented by the
   notes data source, so presentation stops reaching into notes internals. A
   separate cubit per feature is a behaviour change (two sources of truth for the
   open collection) and is out of scope.

## Phase 1 — Audit (this phase)

- Baseline recorded: analyze 5 infos, 260 tests green, Flutter 3.50.2.
- `docs/ARCHITECTURE_AUDIT.md` written: features, violations with file paths,
  what is already right, the five risks.
- This plan.
- Deliverable: the two documents, committed. No code touched.

## Phase 2 — Foundation

1. Create `lib/app/` with `app.dart`, `router/app_router.dart`,
   `router/app_routes.dart`, `di/dependency_injection.dart`.
2. Add `go_router` and `get_it` to `pubspec.yaml`.
3. Move the theme to `lib/theme/`: `tokens/` (`app_colors`, `app_typography`,
   `app_spacing`, `app_radius`, `app_sizes`, `app_shadows`), `components/`
   (button, input, card, dialog, bottom sheet, app bar), `extensions/`,
   `app_theme.dart`, `light_theme.dart`, `dark_theme.dart`. Same values, same
   look; the file split follows the brief.
4. Move `core/l10n` → `core/localization`, `core/widgets` → `shared/widgets/buttons`.
5. Add `core/errors/` (exceptions, failures), `core/result/` (`Result<T>`),
   `core/storage/` (the file and secure storage seams), `core/services/`
   (logger), `core/constants/`.
6. `main.dart` keeps its behaviour and calls `configureDependencies()`.
7. Verify: analyze + tests green, every screen unchanged, build and ship.

## Phase 3 — Feature migration, one feature at a time

Order chosen so each step is small and independently verifiable:

1. **notes** — `data/datasources` (file document store), `data/models`
   (document, settings JSON), `data/repositories` (the repository impl),
   `domain/entities` (pure Dart: drop `foundation`), `domain/repositories`,
   `domain/usecases` (create note, delete note, move to collection, search notes,
   toggle pin). `presentation/screens` (from `pages`), cubit keeps its public
   API so the widgets do not change in this phase.
2. **recordings** — `data/datasources` (recorder, player, transcriber),
   `data/repositories`, `domain` pure (drop `ChangeNotifier`; expose a stream),
   `domain/usecases` (start clip, stop clip, delete clip).
3. **dictation** — `data/datasources` (speech service), `domain` (problem
   mapping stays a pure function), `domain/usecases` (start/stop dictation).
4. **backup** — `data/datasources` (archive reader/writer), `data/models`,
   `domain/repositories` (`BackupRepository`), `domain/usecases` (pack, unpack).
5. **collections** — `domain/repositories/collection_repository.dart`,
   implemented by the notes data source; presentation unchanged.
6. **settings** — `domain/entities/app_settings.dart` (already pure),
   `domain/repositories/settings_repository.dart`, `presentation` sheet only.

Each feature: move files, update imports, register in the composition root,
run analyze and tests, commit, build at the end of the phase.

## Phase 4 — Design system

1. Confirm every token lives in `theme/tokens/` and every component theme in
   `theme/components/`; no raw value left in a widget.
2. Move genuinely shared widgets to `shared/widgets/` (buttons, inputs,
   feedback, layouts) — only those used by more than one feature.
3. `docs/DESIGN_SYSTEM.md`.
4. Verify: the four home goldens and every sheet golden are byte-identical
   except for the version string.

## Phase 5 — State management and routing

1. Split `NotesCubit` along its seams: notes editing and selection stay in the
   notes cubit; the theme, locale and recognition language move to a settings
   cubit; the import/export progress becomes a cubit of its own.
2. Every cubit talks to use cases, never to a data source or a plugin.
3. Move every `showModalBottomSheet` / `showDialog` call behind
   `app/router/app_router.dart`.
4. Verify every flow by hand in the goldens: create, edit, pin, move, delete,
   search, filter, backup, restore, theme switch, language switch.

## Phase 6 — Cleanup

1. Remove the part-file split in `notes_page` where the brief's structure has a
   better home, and any dead code the moves expose.
2. Delete verified-obsolete files (`core/theme` shims, unused exports).
3. Add the architecture guardrail: a test that fails when `domain/` imports
   Flutter, when `presentation/` imports another feature's `data/`, or when a
   widget hardcodes a colour.

## Phase 7 — Validation

1. `dart format lib test` in its own commit.
2. `flutter analyze` clean, `flutter test` green, APK built and installed over
   2.3.1.
3. `docs/ARCHITECTURE.md`, `docs/MIGRATION_REPORT.md`,
   `docs/FEATURE_DEVELOPMENT_GUIDE.md`, `AGENTS.md`, README update.

## What is explicitly not changing

- The visual identity, the copy, the Arabic, the JSON on disk, the package name,
  the signing key, the CI workflows, the 260 existing tests (they may move into
  the mirrored test tree, not be weakened).

## Phase 5 — state management and routing, as this app actually is

Measured before starting: `notes_cubit.dart` is 137 lines, one `Cubit<NotesState>`
composed of six mixins, each in its own part file (selectors, collections,
recordings, notes, import, settings). That is already a split by behaviour over
one state. Five cubits would fragment the state of one screen and change every
widget that reads it, so the split stays as it is and the phase spends its effort
where the dependency rule is still broken:

1. **Domain contracts for the three platform services.** `AudioService`,
   `ClipTranscriber` and `SpeechService` are concrete classes in `data/`, and
   eight widgets name them directly. Each gets a contract in its feature's
   `domain/` with the implementation keeping its current name plus `Impl`, and
   `app/di` binds it. That is what turns the 12 cross-feature data reads into
   domain reads and lets the ratchet in `test/architecture_test.dart` come down.
2. **Backup through the same door**, since `notes_page` calls `BackupService`
   from its data folder today. If the contract has exactly one implementation
   and one caller, say so in the report rather than building it: a wrapper that
   forwards is a layer, not a dependency removal.
3. **Routing.** go_router already owns the two routes and the composition root
   builds the cubit once. Verify every flow the goldens cover still routes the
   same way; nothing to centralise beyond that.

Each step: move, follow imports, keep analyze at the same 5 infos, tests and
goldens green, commit, then the boundary build.
