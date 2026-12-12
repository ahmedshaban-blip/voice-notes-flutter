# Quvlox Notes — migration report

Phases 1 to 3 of the migration to the feature-based clean architecture in
`master-prompt-architecture.md`. This report covers what moved, what the code is
now allowed to do, and what is deliberately left for later phases.

## Where the code stands

```
lib/
├── main.dart
├── app/            app.dart, router/ (go_router), di/ (get_it composition root)
├── core/           app_version, localization (generated), theme tokens, utils
├── theme/          app_theme, light_theme, dark_theme, tokens/, components/
├── shared/         widgets/ (cross-feature widgets only)
└── features/
    ├── notes/        data/{datasources,repositories}  domain/{entities,repositories,usecases}
    │                 presentation/{cubit,screens,widgets}
    ├── recordings/   data/{datasources,models,repositories}  domain/{entities,repositories}
    │                 presentation/widgets
    ├── dictation/    data/{datasources,models}  domain/entities  presentation/widgets
    ├── backup/       data/{datasources,models}  presentation (through notes)
    ├── collections/  domain/entities  presentation/widgets
    └── settings/     presentation/widgets
```

Every feature's `data/` folder now holds only `datasources/`, `models/` and
`repositories/`; nothing sits loose at the data root. Presentation talks to
`domain/`; `domain/` is plain Dart.

## Phase 1 — audit and plan

`docs/ARCHITECTURE_AUDIT.md` and `docs/MIGRATION_PLAN.md`. Baseline measured on
the tree, not assumed: 124 Dart files, 12,894 lines, 260 tests green, analyze
clean apart from 5 `prefer_initializing_formals` infos, no pre-existing
failures.

## Phase 2 — the foundation

- `lib/theme/` split into `tokens/` (colours, type, spacing, radius, shadows,
  sizes, motion) and `components/` (app bar, button, input, card, dialog, sheet,
  tooltip). Values were moved, not changed.
- `app/app.dart`, `app/router/` with go_router and named routes,
  `app/di/dependency_injection.dart` with get_it as the composition root.
- `shared/widgets/` for the widgets more than one feature draws.
- `core/errors`, `core/result`, `core/storage` and `core/services` were **not**
  created: nothing in this app needs them yet, and an empty layer is a lie about
  the architecture. They land with their first real consumer.

## Phase 3 — feature migration

One feature at a time, each commit green before the next:

1. **notes** — pure domain (entities lost their `foundation` import),
   `data/datasources/notes_document_store.dart` (the file IO),
   `data/repositories/notes_repository_impl.dart`, `domain/repositories/
   notes_repository.dart`, and the first use case, `VisibleNotes`, with 4 tests.
   `presentation/pages` became `presentation/screens`.
2. **recordings** — the recorder, player, transcriber and speaker prep moved to
   `data/datasources/`, their result values to `data/models/`, the file IO to
   `data/datasources/recordings_file_store.dart` with
   `data/repositories/recordings_repository_impl.dart` on top, 4 new tests.
3. **dictation** — `speech_problem.dart` became a domain entity (and lost its
   `@immutable`, which was the only Flutter import in it); the mapper and the
   readiness model went to `data/models/`; the speech service and the session
   gate to `data/datasources/`.
4. **backup** — the ZIP container and the backup service to `data/datasources/`;
   the manifest models, the decoder, and the result, progress, pack and restore
   values to `data/models/`.

`test/architecture_test.dart` turns the rules into tests, so they cannot rot
back:

| Rule | Ceiling |
| --- | --- |
| `domain/` imports no Flutter, no `data/`, no `presentation/`, no generated localizations | 0 |
| `core/` and `theme/` import no feature | 0 |
| no `Color(0x…)` outside the palette | 0 |
| one feature imports another (any layer) | 59, may only go down |
| one feature reads another feature's `data/` | 12, may only go down |

The audit found 58 cross-feature import sites. The count is 59 because the notes
list's rule became a use case that needs the collection view type.

## Deliberate deviations, and why

- **No `BackupRepository`, no pack/unpack use cases.** `BackupService` is called
  from the backup actions in the notes screen and hands back a result the sheet
  shows; a contract with one implementation and a use case with one caller would
  add a layer, not remove a dependency. It lands with the cubit split in Phase 5.
- **`collections` and `settings` have no `data/` layer.** Collections and the
  settings are fields of the one persisted `NotesDocument`, written by the notes
  repository. Inventing a separate store for them would be a second source of
  truth for the same JSON file. Their entities stay where they are and their
  widgets stay in their features.
- **12 cross-feature reads into another feature's `data/`.** Every one is a
  widget or the cubit naming a concrete audio, speech or backup service, because
  the service is created on demand and the type must be in scope. The honest fix
  is a domain contract per service, bound in `app/di`, which needs the cubit
  split first. The ratchet keeps the number from growing until then.
- **`Radii.sheet` stays at 6.** Phase 4 owns the token decisions; the goldens
  caught a 16 that came from a typo, and the value is unchanged since.

## Verification

- `flutter analyze`: 5 `prefer_initializing_formals` infos, the same 5 the audit
  recorded, no errors, no warnings.
- `flutter test`: 273 tests green (260 at baseline, 13 added: 4 use case, 4 notes
  repository, 4 recordings repository, 1 architecture rule).
- `tool/screenshots/screenshots_test.dart`: 20 golden boards, light and dark,
  Arabic and English, re-rendered after the version bump. No pixel changed
  except the version line in the settings footer, which is what a version bump
  is supposed to change.
