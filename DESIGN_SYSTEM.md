# Anchor Design System

Single source of truth for all UI stages. Replaces `polish_00_shared_context.md`.

---

## 1. Typography (`Manrope`, bundled offline)

Access via `context.text.*` (`AppTextTokens` in `lib/core/constants/theme.dart`). Max **3 weights per screen**: `300` (hero only), `400` (body), `600`/`700` (labels/titles). Use `AppTypography.tabularFigures` wherever numbers change.

| Token | Size / Line-height | Weight | Tracking | Use |
|---|---|---|---|---|
| `hero` | 44 / 48 | w300 | -1.2 | Primary hero metric (`HeroNumber`) |
| `display` | 32 / 38 | w700 | -0.8 | Large collapsing phone titles |
| `title` | 22 / 28 | w600 | -0.4 | Section/dialog titles |
| `headline` | 17 / 24 | w600 | -0.2 | Card headers, empty-state titles |
| `body` | 15 / 22 | w400 | 0.0 | Standard body copy |
| `bodyStrong` | 15 / 22 | w600 | 0.0 | Emphasized body, row titles |
| `label` | 13 / 18 | w600 | +0.1 | Buttons, chips, segments, labels |
| `caption` | 12 / 16 | w500 | 0.0 | Secondary metadata, hints |
| `micro` | 11 / 14 | w600 | +0.2 | Badges, tags, micro-labels |

---

## 2. Color Tokens (`context.palette.*`)

All hex values live exclusively in `lib/core/constants/theme.dart`. Neutral surfaces (`bg`, `card`, `cardRaised`, `fill`) are blended with the active accent at **3% (light)** / **4% (dark)**.

### Neutrals & Semantic
| Token | Light (base) | Dark (base) | Notes |
|---|---|---|---|
| `bg` (`background`) | `#F6F4F1` + 3% accent | `#131211` + 4% accent | Scaffold background |
| `card` | `#FFFFFF` + 3% accent | `#1C1B19` + 4% accent | Top-level card face |
| `cardRaised` | `#FFFFFF` + 3% accent | `#252320` + 4% accent | Sheets, dialogs, dock, active segment |
| `fill` | `#EEEBE6` + 3% accent | `#2C2A27` + 4% accent | Inputs, tonal rows, tracks, pills |
| `hairline` (`border`) | `#E6E2DC` | `#302E2A` | 1 px dividers & list separators only |
| `textPrimary` | `#1B1A18` | `#F3F0EB` | Primary copy |
| `textSecondary` | `#6C6862` | `#A7A29A` | Secondary copy |
| `textTertiary` (`textMuted`) | `#A09B93` | `#6E6963` | Placeholders, disabled, grabber |
| `accent` / `onAccent` | Refined 7 accents | Refined 7 accents | Iris, Jade, Ember, Saffron, Rose, Lagoon, Plum |
| `accentSoft` | 12% accent over `card` | 18% accent over `card` | Icon badges, selected chips, highlights |
| `success` / `warning` / `danger` | `#2E9968` / `#CC8A14` / `#CC4A4A` | `#4EC28B` / `#E8B048` / `#F27E7E` | `+Soft` variants available |

### Data Colors (softer, accent-independent)
`dataSpent`, `dataLeft`, `dataCaution`, `catFood`, `catTravel`, `catStudy`, `catGym`, `catPersonal`, `catGeneral`, `dataGoal`, `dataCredit` (and `palette.categoryColor(name)`).

---

## 3. Shapes, Spacing & Elevation

### Shapes (`lib/core/design/shapes.dart` — `AppShapes`)
Uses `RoundedSuperellipseBorder` (native squircle).
- `card`: `24` (`AppShapes.cardShape`)
- `tonal`: `20` (`AppShapes.tonalShape`)
- `sheet` / `dialog`: `28` (`AppShapes.sheetShape` top-only / `AppShapes.dialogShape`)
- `tile` / `input`: `16` (`AppShapes.tileShape` / `AppShapes.inputShape`)
- `thumb` / `snackbar`: `14` (`AppShapes.thumbShape` / `AppShapes.snackbarShape`)
- `chip` / `button`: `StadiumBorder` (`AppShapes.chipShape` / `AppShapes.buttonShape`)

### Spacing (`lib/core/constants/dimens.dart` — `AppDimens`)
4-point scale: `space4`, `space8`, `space12`, `space16`, `space20`, `space24`, `space32`, `space48`.

### Shadows (`palette.shadowSoft`, `palette.shadowPop`)
- **Light mode**: `shadowSoft` (`0 1 2 rgba(27,26,24,0.04)` + `0 10 28 rgba(27,26,24,0.06)`) on top-level cards; `shadowPop` on sheets, popovers, floating dock.
- **Dark mode**: zero shadows; rely on tonal lift (`bg` < `card` < `cardRaised` < `fill`).

---

## 4. Shared Components

| Component | Import Path |
|---|---|
| `AppCard` (`.tonal`, `.raised`) | `package:anchor/widgets/app_card.dart` |
| `HeroNumber` (`.countUp`) | `package:anchor/widgets/typography/hero_number.dart` |
| `AppIcons` | `package:anchor/core/design/app_icons.dart` |
| `AppShapes` | `package:anchor/core/design/shapes.dart` |
| `Springs`, `SpringCurve`, `SpringBuilder`, `Motion` | `package:anchor/core/constants/motion.dart` |
| `Haptics` | `package:anchor/core/utils/haptics.dart` |
| `AnimatedCheckbox` | `package:anchor/widgets/motion/animated_checkbox.dart` |
| `AnimatedProgressBar` | `package:anchor/widgets/motion/animated_progress_bar.dart` |
| `PressableScale` | `package:anchor/widgets/motion/pressable_scale.dart` |
| `CountUpText` | `package:anchor/widgets/motion/count_up_text.dart` |
| `Tag` | `package:anchor/widgets/tag.dart` |
| `StatChip` | `package:anchor/widgets/stat_chip.dart` |
| `EmptyState` / `ErrorState` | `package:anchor/widgets/empty_state.dart`, `error_state.dart` |
| `SkeletonBox` | `package:anchor/widgets/skeleton_box.dart` |
| `showAdaptiveSheet` | `package:anchor/widgets/responsive/adaptive_sheet.dart` |
| `ProfileAvatar` | `package:anchor/widgets/profile/profile_avatar.dart` |

---

## 5. Rules: Accent, Surfaces, Icons & Motion

- **Accent**: Use only for primary actions, selected states, focus rings (1.5 px), toggles-on, and **at most one `HeroNumber(accent: true)` per screen**. Everything else stays neutral.
- **Surfaces**: Cards are **borderless**. Use `AppCard.tonal` (`fill`, no shadow) for rows inside cards, and `AppCard.raised` for floating elements. Wrap animated shadowed cards in `RepaintBoundary`. Hairlines (`1 px`, inset `16`) only on dividers, list separators, and focused input rings.
- **Icons**: Lucide line icons via `AppIcons` (`size18`/`20`/`22`/`24`, ~1.5 px stroke; heavier weight on selected nav). Always resolve DB icon keys via `AppIcons.byKey(key)` (never migrate stored keys).
- **Motion & Haptics**:
  - `Springs.gentle` (180, 0.9, ~450 ms): sheets, dialogs, progress.
  - `Springs.snappy` (300, 0.85, ~300 ms): buttons, switches, segments, chips, `PressableScale`.
  - `Springs.bouncy` (260, 0.65, ~450 ms): **Habits only**.
  - `Motion.reduced(context)` swaps springs for 160 ms linear fades.
  - `Haptics.selection()` (toggles, segments, dock), `light()` (primary taps), `success()` (achievements) — Android only.

---

## 6. How to Restyle One Screen (Checklist)

1. Read **only** `DESIGN_SYSTEM.md` and the target screen's own files.
2. **Never** edit shared tokens (`theme.dart`, `shapes.dart`, `motion.dart`) or shared widgets (`lib/widgets/`).
3. If a screen needs a specialized widget not in `lib/widgets/`, build it locally under that screen's folder and list it in the stage report.
4. Preserve all screen behavior, data flow, navigation, and existing tests.
5. Regenerate **only** that screen's golden snapshots if visuals changed.

---

## 7. Do Not

- Do **not** add borders to cards (`AppCard` or custom cards).
- Do **not** use Material `Icons.*` outside `app_icons.dart`.
- Do **not** hardcode hex colors (`Color(0x...)`) or `Colors.<name>` outside `theme.dart`.
- Do **not** wrap scrolling content in `Opacity` layers.
- Do **not** put shadows on list rows (use `AppCard.tonal` or `palette.fill`).
- Do **not** introduce any font other than `Manrope`.
