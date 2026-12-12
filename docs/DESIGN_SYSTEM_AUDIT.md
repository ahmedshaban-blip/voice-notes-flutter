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
