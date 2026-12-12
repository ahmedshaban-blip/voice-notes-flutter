# Quvlox Notes — design system audit (Phase 4)

Measured on the tree at 2.4.0+36 (commit 29d2692), before any Phase 4 change.

## What is already true

| Check | Result |
| --- | --- |
| Raw `Color(0x…)` outside `lib/theme/` | none — the architecture test enforces this |
| `EdgeInsets` with raw numbers outside `lib/theme/` | none; spacing comes from `AppSpacing` |
| Colour access in widgets | through `AppColors.of(context)`, the theme extension |
| Component themes | all seven in `lib/theme/components/` (app bar, button, input, card, dialog, bottom sheet, tooltip) |
| Tokens | seven files in `lib/theme/tokens/` (colours, typography, spacing, radius, shadows, sizes, motion) |
| Shared widgets | one, `shared/widgets/buttons/app_icon_button.dart`, used by two features — which is the bar for moving a widget there |

## What Phase 4 has to fix

1. **36 `fontSize:` literals in widgets.** Type sizes belong to
   `AppTypography`; a widget should take them from the theme's text styles.
   This is the one place where a widget still carries a design value.
2. **`Colors.transparent` in five widgets** (settings segmented control and
   language row, the settings sheet background, the editor's empty key). It is
   not a colour choice so much as "no fill"; either a `transparent` entry on the
   palette or the widget's own `Color(0x00000000)` behind the palette. Decide
   once, not per widget.
3. **Nothing else.** No raw shadows, no raw radii, no raw durations found
   outside the token files.

## Method

- One concern per commit: typography first, then the transparent entries.
- Every commit keeps `flutter analyze` at the same 5 infos and `flutter test`
  green, and re-renders the 20 golden boards. A typography change that moves a
  pixel is a change to the design, so the goldens must be inspected board by
  board and the diff stated, not waved through with `--update-goldens`.

## What Phase 4 changed

1. **One type scale.** `theme/tokens/app_type_scale.dart` names the sixteen
   steps the app draws with, and all 45 `fontSize` sites read from it — widgets,
   component themes, and `AppText` itself. The steps are named by point size,
   because that is all they are: this records the scale, it does not redesign
   it. All 20 golden boards still pass without being re-rendered, which is the
   evidence.
2. **No fill is a palette entry.** `AppColors.none` replaced the nine
   `Colors.transparent` uses, so a feature file no longer reaches into Material
   for a colour.
3. **Two widgets moved to `shared/`.** `GroupLabel` replaces the settings
   sheet's `SheetLabel` and the notes list's `SectionLabel`, which drew the same
   heading; the padding stays the caller's because the two sit at different
   gutters. `IconTile` is the 34-point mist square both the settings action
   cards and the collections sheets were drawing. `Space.s10` joined the spacing
   scale for a padding that was written as a bare 10.
4. **Key caps were left alone.** `BarKey`, `EmptyKey`, `FilledKey`,
   `NewNoteKey`, `RecordKey` and `TextKey` look alike and are not the same
   widget: an outlined 44-point cap, a filled 40-point cap, a bare text key and
   the record key with its live signal differ in fill, border, height, radius
   and press behaviour. One widget with six knobs would be harder to read than
   six small ones, so the consolidation stops at the icon tile they share.
