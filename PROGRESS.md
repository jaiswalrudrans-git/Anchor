# Anchor App - Project Progress Log

## Current Status: UI Stage 1 — App Chrome Complete

### UI Stage 1: App Chrome (Large Titles, Dock, Sidebar, Quick Add, Profile Menu)

- **Large Collapsing Titles (`lib/widgets/layout/large_title_header.dart`, `lib/widgets/layout/app_page_header.dart`)**:
  - Built sliver `LargeTitleHeader` for phone viewports (`< 600` dp) with a pinned 56 dp slim top row, identical right-aligned action slots (`[page actions, refresh, avatar]`), `display`-style large title + optional `caption` subtitle, and ~48 dp collapse with `Springs.snappy` drag-end snap and collapse-only bottom hairline.
  - Mounted `LargeTitleHeader` on phone and restyled slim `AppPageHeader` (Manrope, `bg` fill, hairline bottom only when scrolled) on `>= 600` dp across `HomeScreen` (greeting moved into header on phone, kept in body on `>= 600` dp), `AcademicsScreen`, `ExpensesScreen`, and `HabitsScreen`.
- **Floating Dock & Quick Add (`lib/widgets/navigation/floating_dock.dart`, `lib/widgets/navigation/quick_add_button.dart`)**:
  - Refined `FloatingDock` to 64 dp pill on borderless `cardRaised` (`shadowPop` in light, tonal in dark), Lucide 22 dp icons, `micro` w600 labels, 52 dp `accentSoft` bubble with 1 px 30% accent edge, 5 dp notch gap, `Springs.gentle` glide, `Springs.snappy` pop, `Haptics.selection()`, and reduced-motion instant swap.
  - Refined `QuickAddButton` to 56 dp accent circle with light-only soft accent shadow, Lucide `+` with `Springs.snappy` 45° rotation on open, and full-width accent pill with `Ctrl N` in `micro` on expanded sidebar.
- **Sidebar, Rail, Profile Menu & Shell Transitions (`lib/widgets/navigation/side_nav.dart`, `lib/widgets/profile/profile_menu.dart`, `lib/screens/main_shell.dart`)**:
  - Restyled `SideNav` (`card` surface with 1 px right hairline, no footer divider, Manrope 600 wordmark, 44 dp squircle nav rows with `Springs.snappy` sliding highlight, `caption` version, `micro` rail labels) and `ProfileMenu` (`cardRaised` surface, `Springs.snappy` sliding-thumb segmented controls for Appearance & Animations, 36 dp accent swatches with 2 px `textPrimary` ring, destructive tonal Sign out row).
  - Updated `MainShell` with Lucide nav icons, 200 ms state-preserving cross-fade-through (`_FadeThroughIndexedStack`), and floating snackbar clearance above the phone dock.
- **Chrome Verification & Goldens (`test/stage1_chrome_test.dart`, `test/app_page_header_test.dart`, `test/side_nav_test.dart`)**:
  - Verified collapse math at scroll 0/24/48/120, cross-tab action x-alignment, overflow-free `textScale 1.3` across `320x568`/`360x640`/`412x915`/`844x390`, single greeting on phone, profile menu from all 4 tabs, updated 4 header goldens, and added dock + sidebar/rail goldens.

---

### UI Stage 0: Design Foundation (Typography, Palette, Surfaces, Shapes, Icons, Motion, Shared Widgets)

- **Typography (`Manrope` offline, `lib/core/constants/theme.dart`, `lib/widgets/typography/hero_number.dart`)**:
  - Bundled `Manrope` static TTF weights (300, 400, 500, 600, 700) + `OFL-Manrope.txt` in `assets/fonts/`; removed `Inter` font files and references.
  - Added `AppTextTokens` (`context.text.*`: `hero`, `display`, `title`, `headline`, `body`, `bodyStrong`, `label`, `caption`, `micro`).
  - Built `HeroNumber` (`.countUp` supported) with light hero numerals, baseline-aligned bold units (and `₹` prefix at 55% w600), `FittedBox(scaleDown)`, and 1.3 max text scale clamp.
- **Color Palette & Accents (`lib/core/constants/theme.dart`)**:
  - Warm off-white light neutrals (`#F6F4F1`, `#FFFFFF`, `#EEEBE6`) blended 3% with active accent; deep warm charcoal dark neutrals (`#131211`, `#1C1B19`, `#252320`, `#2C2A27`) blended 4% with active accent.
  - Refined all 7 `AppAccent` hues (Iris, Jade, Ember, Saffron, Rose, Lagoon, Plum) and softened the 11 data colors (`dataSpent`, `dataLeft`, `dataCaution`, 6 category colors, `dataGoal`, `dataCredit`) while maintaining contrast.
- **Shapes & Surfaces (`lib/core/design/shapes.dart`, `lib/widgets/app_card.dart`)**:
  - `AppShapes.squircle(r)` backed by Flutter 3.47 `RoundedSuperellipseBorder` (`card` 24, `tonal` 20, `sheet`/`dialog` 28, `tile`/`input` 16, `thumb`/`snackbar` 14, `chip`/`button` stadium).
  - Rewrote `AppCard` as borderless squircle surfaces with `standard` (`shadowSoft` light / tonal dark), `.tonal` (`fill`, no shadow), and `.raised` (`cardRaised`, `shadowPop` light).
- **Icons (`lib/core/design/app_icons.dart`)**:
  - Added `lucide_icons_flutter` and centralized `AppIcons` (~1.5 px stroke via `LucideIcons300`, 2.0 px selected nav via `LucideIcons`), preserving all 24 DB habit keys and expense/goal keys via `AppIcons.byKey(...)`. Converted all `lib/widgets/` and `lib/core/` usages away from `Icons.`.
- **Motion & Haptics (`lib/core/constants/motion.dart`, `lib/core/utils/haptics.dart`)**:
  - Added `Springs` (`gentle`, `snappy`, `bouncy` for Habits only), `SpringCurve`, `SpringBuilder`, `Motion.animateSpring`, and `Haptics.selection()`. Reduced motion swaps springs for 160 ms linear fades.
- **Shared Widgets & Documentation (`DESIGN_SYSTEM.md`)**:
  - Restyled `AppCard`, `Tag`, `StatChip`, `EmptyState`, `ErrorState`, `SkeletonBox`, `AnimatedCheckbox` (circular 22 dp), `AnimatedProgressBar` (6 px pill), `PressableScale`, `showAdaptiveSheet`, `ProfileAvatar`, and `ThemeData` component themes with unchanged public APIs.
  - Created `DESIGN_SYSTEM.md` as the single source of truth for subsequent UI stages.

---

### Phase 12: Notifications V2 — Separate Timing & Per-Item Reminders

- **Per-Category Independent Timing & High-Importance Channels (`_v2`)**:
  - Replaced legacy shared timing and quiet hours with 6 high-importance, public-visibility Android channels (`tasks_v2`, `plan_v2`, `academics_v2`, `habits_v2`, `expenses_v2`, `summary_v2`) and deleted legacy channels (`academics`, `habits`, `expenses`, `anchor_academic_reminders`).
  - **Tasks**: Optional time chip (`Add time` / `6:00 PM ×`) in inline Today bar, Tomorrow inline input, `AddTodoSheet`, and `QuickAddSheet` via `ReminderTimeSheet` (past times greyed/unselectable for today). Task row bell opens the same picker; rescheduling and rollover clear `remind_time` (reschedule shows `Reminder cleared for the new date` with `Set time`).
  - **Daily Plan**: Single morning notification at `morningTime` (default `08:00`) merging `Rollover alert` and `Morning plan` (or `Plan your day` / `Add task` nudge when empty), plus `Evening nudge` at `eveningTime` (default `20:00`, skipped when 0 tasks remain).
  - **Academics**: Fixed exam times (day before 8:00 PM, morning of 8:00 AM) and assignment day-before 8:00 PM, plus optional per-assignment extra reminder (`remind_at`) with future validation and bell badge.
  - **Habits**: Per-habit `Remind me` switch, start time (default `20:00`), optional 2–6 evenly spaced reminders until an `Until` time (rounded to 5 minutes, minimum 30 min spacing), scheduled only on the habit's `scheduled_days`, cancelled for today on check-off, and bundled under `anchor_habits_group`.
  - **Expenses**: Daily `"Log today's spending"` reminder (default `21:00`, skipped when any debit or credit entry is logged today) and `Weekly spending summary` (default Sunday `20:00`: `₹X spent this week · Top: Cat P% · ₹Y left`).
  - **Snooze (`RemoteInput`)**: `Snooze` action on tasks, habits, and daily expense reminders with chips (`10 min`, `15 min`, `30 min`, `1 hour`) and free-form input (`45`, `45m`, `1.5h`, `1h30`, etc., 1 min–12 hours; invalid input snoozes 10 min with `"Couldn't read that, snoozed 10 min"`), handled in headless background isolate `notificationBackgroundResponseHandler` alongside `Mark done`.

- **Deterministic Non-Overlapping ID Ranges & 400-Alarm Budget (`lib/core/services/notification_scheduler.dart`)**:
  - `100,000,000 – 189,999,999`: Academics (`slot 0` morningOf, `1` dayBefore, `4` overdue, `5` extra `remindAt`)
  - `200,000,000 – 289,999,999`: Habits (7-day window × up to 6 repeats/day)
  - `300,000,000 – 300,000,099`: Expenses daily (`+0..6`), Credit bill (`+10..11`), Weekly summary (`+20..26`)
  - `400,000,000 – 489,999,999`: Timed tasks (30-day window)
  - `500,000,000 – 500,999,999`: Daily plan morning & evening (7-day window)
  - `600,000,000 – 689,999,999`: Snoozed notifications
  - `999,999,990 – 999,999,999`: Test notifications
  - `NotificationBudget`: Caps pending alarms at 400; today and tomorrow are always scheduled completely, then later days are added nearest-first.

- **Database Migration (`supabase/migrations/009_notification_times.sql`) & One-Time App Migration**:
  - Additive columns on `public.todos` (`remind_time time`), `public.academic_items` (`remind_at timestamptz`), and `public.habits` (`reminder_enabled`, `reminder_time`, `reminder_repeat_count`, `reminder_until`).
  - One-time `notif_v2_migrated` migration preserves legacy expense and habit reminder settings, drops quiet hours and custom exam/assignment offsets, cancels old alarms, and re-syncs under `_v2` channels.

- **Known Limitations**:
  - Notification copy (e.g., weekly spending summary, morning plan) is computed at the last sync (app open/resume or data mutation). Opening the app at least once a week keeps the 7-day rolling window full.
  - Windows remains a silent no-op for local notification scheduling; tasks/reminders created on PC ring on Android after syncing.

---

### Phase 11: Expenses Credit Account & Two-Way Straight-Line Wallet Deck Complete — ALL TESTS PASSING

### Phase 11: Expenses Credit Account & Two-Way Straight-Line Card Swipe

- **Two-Account Mental Model (`lib/models/expense_transaction.dart`, `lib/core/utils/credit_math.dart`, `lib/providers/expenses_providers.dart`)**:
  - **Debit**: Debit card + cash together (all legacy transactions default to `account = 'debit'`).
  - **Credit**: Separate credit card account. Credit purchases (`tx_type = 'spent'`, `account = 'credit'`) increase what you owe without reducing Debit remaining balance; bill payments (`tx_type = 'credit_payment'`, `account = 'credit'`) reduce both Debit remaining balance and what you owe.
  - **Per-Month Accounting Formulas (date-only boundaries, history as single source of truth)**:
    - `spentDebit` = sum of `spent` where `account = 'debit'`
    - `creditTaken` = sum of `spent` where `account = 'credit'`
    - `creditRepaid` = sum of `credit_payment`
    - `carriedIn` = (all `creditTaken` before month $M$) $-$ (all `creditRepaid` before month $M$)
    - `outstanding` = `carriedIn + creditTaken - creditRepaid` (negative = paid ahead)
    - **Debit wallet outflow** = `spentDebit + creditRepaid` (used by remaining balance, safe pace, daily limit, month rollover leftover, and spending bar tones)
    - **Category analysis** = `spentDebit + creditTaken` (never `credit_payment`, `saved`, `received`, or `goal_*`)

- **Database Migration `supabase/migrations/008_credit_account.sql`**:
  - Additive `account` column (`'debit' | 'credit'`, default `'debit'`) + index `(user_id, account, tx_date)` on `public.expense_transactions`.
  - Relaxed `expense_transactions_tx_type_check` to include `'credit_payment'`, plus account/type consistency constraint.
  - New `public.credit_settings` table (`user_id`, `credit_limit`, `bill_due_day`, `updated_at`) with owner-only RLS policies.
  - Added `credit_taken`, `credit_repaid`, `credit_owed_end` columns (default `0`) to `public.expense_month_summaries`.

- **`dataCredit` Theme Token (`lib/core/constants/theme.dart`)**:
  - Light `#5B5FE0`, Dark `#8A8EFF` (verified $\ge 3:1$ contrast vs card faces across all 7 accents).

- **5-Card Deck & Straight-Line Two-Way Swipe Choreography v2 (`lib/screens/expenses/widgets/wallet_deck.dart`, `wallet_deck_physics.dart`)**:
  - Generic over $N$ cards: active month has 5 cards (`This month`, `Today`, `Credit`, `Categories`, `Goal`); past months have 3 (`This month`, `Credit`, `Categories`).
  - Both swipe directions (right-to-left and left-to-right) advance forward to the next card along a **two-phase straight-line path** ($T = 0.55 \times W_{deck}$, zero arc, zero tilt/rotation, zero lift): Phase 1 ($p \in [0, 0.5)$) slides horizontally out at $y = 0, \text{scale} = 1$; paint order swaps at $p = 0.5$; Phase 2 ($p \in [0.5, 1]$) slides linearly back to center while interpolating $y$ and $\text{scale}$ to the back slot.
  - Signed drag & fling support (`|x| >= 0.30T` or `|v| >= 600 dp/s`) across touch, mouse, trackpad pan-zoom, and horizontal scroll; `‹` chevron and `Left` arrow play the exact reverse.

- **Log Form, Ledger, History & Credit Bill Notifications**:
  - Top `Debit | Credit` toggle persisted via `last_account` in `SharedPreferences` (shared across `AddTransactionSheet` and `QuickAddSheet`).
  - `MonthlyLedgerTab`: `All | Debit | Credit` filter chips synced with `CategoriesCard`, credit badges, `on credit` micro-labels, `Bill` chips, day header credit suffix, and paid-ahead delete confirmation.
  - `ExpensesHistoryTab`: shows `Credit taken`, `Credit paid`, and `Still owed at month end` when credit activity exists.
  - Notifications: optional `Credit bill reminder` toggle (default off) scheduling 2 days before and on `bill_due_day` when `outstanding > 0`; daily expense smart skip counts credit entries.

---

### Phase 10: Expenses Wallet Deck Overhaul, DataColors Palette & Windows Motion Settings

- **Card-Over-Card Slide Physics (`lib/screens/expenses/widgets/wallet_deck.dart`)**:
  - Replaced legacy throw-away animation with Google/Samsung Wallet card-over-card slide feel.
  - Forward transition: front card slides along $x(p) = \pm W_{max} \sin(\pi p)$, swaps paint order at $p = 0.5$ under the rising next card, and tucks behind to resting slot 3/2 at center. Reverse for backward transition.
  - Continuous drag following with `p = asin(|dx| / Wmax) / pi`, releasing into spring simulation (`stiffness: 260.0`, `damping: 25.0`) with interactive mid-flight re-grab.
  - Full desktop input support: mouse drag via `HorizontalDragGestureRecognizer` (`supportedDevices: touch, mouse, stylus, trackpad`), horizontal trackpad/wheel swipe with 350 ms cooldown via `PointerScrollEvent`, and left/right keyboard arrows.

- **Desktop Layering and Clipping**:
  - Deck container strictly wrapped in `ClipRect` and `RepaintBoundary` within the normal layout flow. Cards never paint outside the deck area or bleed over the header, segmented toggle, or ledger.
  - Avoids `Opacity` and `saveLayer` inside the deck stack; uses `RepaintBoundary` on cards and blends dark scrim colors directly to guarantee steady 120 Hz performance.

- **Windows & Desktop Motion Disabling Fix (`lib/core/constants/motion.dart`)**:
  - **The Root Cause**: On Windows desktop, accessibility settings often set `disableAnimations` to `true` by default, which silenced all animations across the app.
  - **The Fix**: Replaced all direct reads of `MediaQuery.disableAnimations` across the codebase with `Motion.reduced(context)`.
  - Added 3-way `MotionMode` (`full`, `reduced`, `system`) with persistent storage (`motion_mode` in `SharedPreferences`, defaulting to `full`).
  - Added user control under `ANIMATIONS` in `ProfileMenu` (`Full | Reduced | System`).
  - Reduced motion mode plays a short 160 ms straight slide.

- **Consistent `DeckCardFrame` Architecture (`deck_card_frame.dart`)**:
  - Unified frame across all 4 cards (This Month, Today, Categories, Goal) with width derived from `LayoutBuilder` (max 440 dp, aspect ratio 1.586, clamped 190–240 dp, radius 24, padding 16–20 dp).
  - Subtle dark mode tint blending (14% on dark, 10% on light) with 1 px 30% alpha border and delicate background arc watermark (`CardArcPatternPainter`).
  - Responsive layout: Details column rows use `Expanded` and compact shrinkWrap controls, completely preventing RenderFlex overflow at 360x640 mobile viewports under 1.3 text scale.

- **DataColors Palette in `theme.dart`**:
  - Added 10 high-contrast data tokens (`dataSpent`, `dataLeft`, `dataCaution`, `catFood`, `catTravel`, `catStudy`, `catGym`, `catPersonal`, `catGeneral`, `dataGoal`) to `AppPalette` in both Light and Dark modes.
  - Added `categoryColor(String? category)` helper.
  - Cleaned up legacy `accentDeep`/`onAccentDeep` and fixed `selectedFill` in light mode to use `accentCol` (eliminating the black segmented toggle bug).

- **Self-Explaining Rings & Modal Sheets**:
  - **This Month & Today**: 104 dp two-segment ring (`TwoSegmentProgressRing`) with 4° gap, clockwise spent sweep, left/caution balance sweep, and compact currency center. Legend dots and safe daily pace indicator.
  - **Categories Card**: 3x2 grid filling the card (60 dp rings, stroke 6), `Month | Week` toggle, tap-to-select with 1.12 scale, 40% dimming of unselected rings, and ledger filter synchronization.
  - **Goal Card**: 104 dp `dataGoal` ring, quick-add chips (`+₹100`, `+₹500`, `+₹1,000`), and `All goals` button.
  - **MonthDetailsSheet**: Weekly spending 4–5 bar chart with current week highlight, metrics grid, and top 3 expenses.
  - **TodayDetailsSheet**: Daily limit progress bar, `+ Log` button, and today's transactions list with swipe/hover delete.

- **Supabase Migration `007_savings_goals.sql`**:
  - Verified executed in Supabase production: General savings goals created for all existing user accounts (`general_goals_created = 2`).

- **Verification & Test Status**:
  - `dart analyze`: **0 issues found** (100% clean).
  - `flutter test test/guards/`: **9/9 passed** (Zero hardcoded colors, dark surface compliant).
  - `flutter test test/expenses_widget_test.dart`: **7/7 passed**.
  - `flutter test test/expenses_polish_test.dart`: **11/11 passed**.
  - `flutter test test/expenses_redesign_test.dart`: **26/26 passed**.
  - `flutter test test/widget_sync_test.dart` & `test/habits_widget_test.dart`: **31/31 passed**.

---

### Phase 9: Universal Shared Page Header (`AppPageHeader`)

- **Root Cause & Visual Alignment Fix (`lib/widgets/layout/app_page_header.dart`)**:
  - **The Problem**: Refresh icon and profile avatar were floating near the middle of page headers (~55% width) or missing entirely (Expenses had no avatar), with inconsistent spacing, alignment, and per-page ad-hoc implementations across the four main tabs (`Home`, `Academics`, `Expenses`, `Habits`).
  - **Universal Sizing Architecture**: Sized from actual available width (`LayoutBuilder` / `MediaQuery`), never fixed offsets or arbitrary centering. Implements `PreferredSizeWidget` with responsive height tokens: 56 dp (compact), 60 dp (medium), 64 dp (expanded), 48 dp (short screens < 480 dp), with text-scale-aware scaling clamped between 0.85 and 1.3.
  - **Zero Safe Area Padding on Windows Desktop**: Automatic status bar inset handling via `SafeArea(bottom: false)`, with 0 top inset on Windows.
  - **Content Margin Alignment & Centering**: Outer container centers within max 1200 dp with matching horizontal content padding: 16 dp (compact < 600 dp), 24 dp (medium 600–899 dp), 32 dp (expanded $\ge 900$ dp).

- **Strict Right-to-Left Action Slots & Visual Boundary Compensation**:
  - **Fixed Slot Order (Right to Left)**:
    1. **Profile Avatar (Rightmost)**: 36 dp circular avatar inside 44 dp minimum tap target, opens `ProfileMenu.show(context)` on tap with tooltip "Profile and appearance".
    2. **Refresh Button**: 22 dp icon inside 44 dp minimum tap target with 600 ms single-turn rotating animation (`Curves.easeOutCubic`) and tooltip "Refresh".
    3. **Page-Specific Actions**: Optional actions (e.g. `+ New Habit` on Habits).
  - **Negative Visual Compensation**: 44 dp `IconButton` and 44 dp avatar tap targets have 11 dp and 4 dp of touch inset respectively. Using `OverflowBox(minWidth: 44, minHeight: 44, maxWidth: 44, maxHeight: 44)` inside exact-sized layout boxes (22 dp for refresh icon, 36 dp for avatar) allows the visible glyph and circle edges to directly define the layout bounds. The avatar's right edge aligns flush to the content right margin, and the refresh icon sits exactly 8 dp to the left of the avatar across all tabs.
  - **Adaptive Action Collapse (`AppHeaderAction` & `AppHeaderScope`)**: When available header width minus actions width is $< 120$ dp (e.g. 320 dp mobile at 1.3 text scale), labeled actions collapse to a 40x40 icon-only button with tooltip, ensuring page titles never overlap or cause layout overflows.
  - **Desktop Keyboard Shortcuts**: `CallbackShortcuts` wrapping `Focus(autofocus: true)` provides global `Ctrl+R` and `F5` refresh shortcuts.

- **Design System Tokens (`lib/core/constants/dimens.dart`)**:
  - `headerHeightCompact` (56.0), `headerHeightMedium` (60.0), `headerHeightExpanded` (64.0), `headerHeightShort` (48.0).
  - `headerAvatarSize` (36.0), `headerAvatarTapSize` (44.0).
  - `headerRefreshIconSize` (22.0), `headerRefreshTapSize` (44.0).
  - `headerActionHeight` (40.0), `headerActionGap` (8.0).
  - `headerTitleCollapseThreshold` (120.0).

- **Screen Integrations**:
  - `lib/screens/home/home_screen.dart`: Integrated `AppPageHeader(title: 'Home', onRefresh: _handleRefresh, avatarKey: Key('home_profile_avatar_button'))`.
  - `lib/screens/academics/academics_screen.dart`: Integrated `AppPageHeader(title: 'Academics', onRefresh: ...)`.
  - `lib/screens/expenses/expenses_screen.dart`: Integrated `AppPageHeader(title: 'Expenses', onRefresh: ..., refreshKey: Key('expenses_refresh_button'))`.
  - `lib/screens/habits/habits_screen.dart`: Integrated `AppPageHeader(title: 'Habits', actions: [AppHeaderAction(...)], onRefresh: ...)`.
  - `lib/widgets/responsive/page_top_bar.dart`: Converted to lightweight backwards-compatible delegate pointing to `AppPageHeader`.

- **Automated Verification & Golden Suite**:
  - `test/app_page_header_test.dart`: **68/68 PASSED**
    - Matrix tests across 7 viewports (`320x568`, `360x640`, `412x915`, `600x960`, `768x1024`, `1280x800`, `1920x1080`) $\times$ 2 text scales (1.0, 1.3) $\times$ 4 tabs = 56 tests.
    - Cross-tab slot consistency test: pixel coordinates of refresh button and profile avatar match across all tabs.
    - Adaptive collapse & title truncation tests.
    - Live window resize tests (599 $\to$ 600 $\to$ 900 $\to$ 1280 dp).
    - Interactive controls, `ProfileMenu` popover/sheet, 600 ms refresh rotation animation, and `Ctrl+R` shortcuts.
    - 4 Golden snapshot tests in `test/goldens/` (360 dp light Iris, 360 dp dark Jade, 1280 dp light Iris, 1280 dp dark Jade).
  - `test/expenses_widget_test.dart` & `test/expenses_polish_test.dart`: **18/18 PASSED**.
  - `test/guards/` (`no_hardcoded_colors_test.dart` & `dark_surfaces_test.dart`): **100% PASSED** (0 hardcoded colors, dark theme compliant).
  - `dart analyze`: **0 issues found** (100% clean).

---

### Phase 8: Expenses Redesign & Savings Goals ("Dream Buys") Overhaul

- **Interactive Wallet-Style Stacked Deck of 4 Cards (`lib/screens/expenses/widgets/wallet_deck.dart`)**:
  - Replaced the 4 static summary boxes and progress bar with an interactive stacked deck featuring continuous spring physics (`SpringSimulation`), drag rotation/translation, fling completion, dots indicator (`Key('wallet_deck_dot_$i')`), swipe gestures on touch, mouse wheel and left/right chevrons on desktop, and arrow key navigation.
  - **120 Hz Optimized**: Avoids `Opacity` and `saveLayer` inside the deck; uses `RepaintBoundary` around cards and blends scrim colors directly over card backgrounds.
  - **Card 1: This Month (`this_month_card.dart`)**: Animated progress ring (`CardProgressRing`), dynamic status chip ("On Track", "Over Budget", "Tight"), safe daily pace indicator, and monthly budget quick edit (`Key('edit_allowance_button')`).
  - **Card 2: Today (`today_card.dart`)**: Today's spent amount vs dynamic daily limit (`(monthlyBudget - spentBeforeToday) / daysRemainingInMonth`), category mini-chips for today's logs, and safe balance status.
  - **Card 3: Categories (`categories_card.dart`)**: 2x2 grid of mini category progress rings with percentage of total spend; tapping any ring filters the ledger tab to that category.
  - **Card 4: Goal / "Dream Buy" (`goal_card.dart`)**: Featured savings goal card showing progress bar, target vs saved amount, days to target, and quick actions ("+ Add Money", "Mark as Bought", and "+ Create Dream Buy" empty state).
  - **Closed Past Months**: Automatically collapses deck to 2 cards (This Month summary + Categories mini-rings) and hides the "+ Log" header action.

- **Savings Goals ("Dream Buys") (`lib/models/savings_goal.dart`, `lib/screens/expenses/widgets/goals_sheet.dart`)**:
  - Replaced Savings Locker with a full multi-goal system:
    - Target amounts, saved amounts, priority, target dates, and emoji icons.
    - 1 featured goal pinned to Card 4 on the deck.
    - Manual allocation modal ("+ Add Money") allowing users to transfer from General Savings or add directly.
    - Safety confirmation dialog on withdrawals ("Take out ₹X?").
    - "Mark as Bought": celebrated completion that records a neutral ledger row (`tx_type = 'goal_bought'`) without reducing remaining monthly budget.
    - Goal deletion safely returns accumulated funds to the user's General Savings goal.

- **Amount-First Smart Logging (`lib/screens/expenses/widgets/add_transaction_sheet.dart`, `lib/core/utils/category_guesser.dart`)**:
  - Focuses immediately on a 32 sp bold amount input with autofocus and Indian digit grouping (`IndianGroupingInputFormatter`).
  - **CategoryGuesser**:
    - Precedence: Exact matches from user's last 90 days transaction history override default keywords.
    - Common Indian items dictionary (`chai`, `samosa`, `biryani`, `swiggy`, `zomato`, `metro`, `auto`, `ola`, `uber`, `recharge`, `wifi`, `textbook`, `xerox`, etc.).
    - Multi-item connector parsing (`and`, `+`, `&`, `,`): distinguishes single-category combos from multi-category mixed carts (`Food and College/Study`).
    - Visual `Auto` badge when guessed; user tap switches to manual category pill selection.
  - **Recent Items Chips (`lib/core/utils/recent_items_helper.dart`)**:
    - Surfaces 4–5 most frequent and recent items from the past 90 days as 1-tap chips pre-filling title, category, and average amount.

- **Simplified Ledger & Visual Polish (`lib/screens/expenses/widgets/monthly_ledger_tab.dart`)**:
  - Slim 56 dp rows with large amount display, category caption (no clock time), and color-coded status.
  - Touch swipe-to-delete (`Key('tx_dismiss_${tx.id}')`) with unmount-safe SnackBar Undo and atomic goal balance restoration.
  - Desktop hover delete button.
  - Filter chip banner when arriving from Categories card tap, with 1-tap dismissal ("Clear filter").
  - `MonthSelector` title and card stat rows wrapped in `Flexible` + `TextOverflow.ellipsis` to support narrow 320x568 viewports and 1.3x text scaling with 0 overflows.

- **Database Migration (`supabase/migrations/007_savings_goals.sql`)**:
  - Idempotent migration adding `public.savings_goals` table with RLS policies, indices, and constraints.
  - Extended `expense_transactions.goal_id` and updated `expense_transactions_tx_type_check` to support `goal_in`, `goal_out`, and `goal_bought`.
  - Migrated legacy `expense_settings.total_savings` into a default `'General'` savings goal.
  - Atomic PostgreSQL RPC functions: `goal_add`, `goal_take_out`, `goal_move`, `goal_mark_bought`, `goal_delete`, `goal_reverse_transaction`.

- **Design System & Zero Hardcoded Colors**:
  - Added semantic tokens `accentDeep` and `onAccentDeep` to `AppPalette` in `theme.dart` across all 7 accent palettes in both light and dark themes.
  - Verified 100% compliance with `test/guards/no_hardcoded_colors_test.dart` and `test/guards/dark_surfaces_test.dart`.

- **Automated Verification**:
  - Full automated suite: **69/69 passed** across all expenses, quick add, polish, guards, and redesign tests (`test/expenses_redesign_test.dart`, `test/expenses_unit_test.dart`, `test/expenses_widget_test.dart`, `test/expenses_polish_test.dart`, `test/guards/`, `test/quick_add_test.dart`).
  - **0 issues found** on `dart analyze`.

---

### Phase 7: PC / Windows Docked Sidebar & Standalone Installer Packaging

- **Docked Left Sidebar Navigation (`lib/widgets/navigation/side_nav.dart`)**:
  - Replaced legacy floating rail with a docked left sidebar (Notion / Linear style) adhering to responsive design rules.
  - **Compact Rail (600–899 dp, width 80 dp)**:
    - 32 dp centered `AnchorMark` brand mark.
    - 48 dp circular Add button.
    - 4 top-aligned destinations (each 64 dp tall, 4 dp gap) with a 56x32 dp pill positioned strictly behind the icon and an 11 sp label below (zero overlap guarantee verified by tests).
  - **Full Sidebar (>= 900 dp, width 248 dp)**:
    - 48 dp brand lockup row with 28 dp `AnchorMark` and 20 sp bold `anchor` wordmark.
    - Full-width Add button (height 44 dp, radius 12 dp) featuring a `Ctrl N` hint chip and no glow/colored shadow.
    - `Menu` section header.
    - 4 full-width destination rows (height 44 dp, 4 dp gap) with a shared sliding `accentSoft` highlight container and a left 3x20 dp accent bar indicator.
    - Footer with collapse toggle (`chevron_left`), 1 px hairline border, and `v1.0.0` version indicator.
  - **Persistence & Keyboard Navigation**:
    - Sidebar collapse preference persisted via `SharedPreferences` (`sidebar_collapsed`), active only at >= 900 dp.
    - Expand toggle (`chevron_right`) at bottom of rail when collapsed.
    - Global keyboard shortcuts: `Ctrl+N` (Quick Add), `Ctrl+1..4` (Destination tabs), `Ctrl+B` (Toggle sidebar collapse), `Esc` (Close sheets).
    - Full keyboard navigation with 2 px accent focus ring and Arrow keys, Home, End, Enter, and Space support.

- **Responsive Page Layouts**:
  - **PageTopBar (`lib/widgets/responsive/page_top_bar.dart`)**: 64 dp top bar (56 dp on compact mobile) with hairline border, aligning title and actions with content margins.
  - **PageContainer (`lib/widgets/responsive/page_container.dart`)**: Centered layout with `maxWidth = 1200.0` and adaptive horizontal padding (16 / 24 / 32 dp).
  - Centered dialogs in `showAdaptiveSheet` offset by sidebar width so modals center perfectly over the content area.

- **Standalone Windows Executable Packaging**:
  - **Standalone Setup Executable (`dist\Anchor-Setup.exe`, 14.5 MB)**:
    - Built via Windows native `IExpress` self-extracting packaging engine.
    - Bundles `anchor.exe`, all plugin DLLs (`flutter_windows.dll`, `app_links_plugin.dll`, `url_launcher_windows_plugin.dll`, `flutter_timezone_plugin.dll`, `screen_retriever_windows_plugin.dll`, `window_manager_plugin.dll`, `flutter_local_notifications_windows.dll`), and the `data/` asset bundle into a single self-contained executable.
    - Automatically installs to `%LOCALAPPDATA%\Programs\Anchor` and creates Windows Desktop (`Anchor.lnk`) and Start Menu shortcuts.
    - Eliminates "DLL not found" errors when executed from any directory or downloaded standalone.
  - **Portable Windows Distribution (`dist\Anchor-Windows-x64\`, `dist\Anchor-Windows-x64.zip`)**:
    - Complete folder containing runtime binaries, assets, `Create-Desktop-Shortcut.bat`, and `Install-Anchor.bat`.
  - **Updated Desktop Setup**:
    - Deployed `Anchor-Setup.exe` and updated `Anchor-Windows-x64` directly onto user's Desktop with functioning Desktop shortcut.

- **Automated Verification**:
  - **344/344 tests passed** across all test suites (`flutter test`).
  - **0 issues found** on `dart analyze`.

---

### Final Stage Summary: Release Optimization, Performance & Production Packaging

- **Phase 1: Code Clean-Up & Dead Code Elimination**:
  - **Strict Static Analysis**: Enforced analyzer error severity and linter rules in `analysis_options.yaml` (`avoid_print`, `unused_element`, `unused_field`, `unused_import`, `unused_local_variable`, `unused_catch_clause`, `unnecessary_null_checks`, `prefer_const_constructors`, `prefer_const_declarations`, `prefer_final_fields`, `prefer_final_locals`, `use_build_context_synchronously`, `cancel_subscriptions`, `close_sinks`).
  - **Zero Debug Residue**: Replaced every ad-hoc `debugPrint` and `print` across `lib/` with centralized `AppLog` (`lib/core/utils/app_log.dart`), which cleanly no-ops in release builds (`kReleaseMode`).
  - **Dead Code & Leftovers**: Eliminated unused dependencies (`cupertino_icons`, `dio`). Cleared commented-out Flutter boilerplate in `pubspec.yaml` and `res/drawable*/launch_background.xml`.
  - **Automated Fix & Format**: Applied 47 automatic code fixes via `dart fix --apply` and formatted entire codebase using `dart format .`.
  - **Zero Hardcoded Colors Guard**: Replaced fallback error widget text color with `palette?.textMuted`; verified 100% pass on `test/guards/no_hardcoded_colors_test.dart` and `test/guards/dark_surfaces_test.dart`.

- **Phase 2: Performance (Smooth 120 Hz Target & Frame Budget)**:
  - **Display Rate Negotiation**: Integrated `flutter_displaymode 0.7.0` on Android startup (`main()`) to request maximum device refresh rate (90 Hz / 120 Hz) with fallback safety.
  - **Ticker & Animation Throttling**: Wrapped hidden `IndexedStack` pages in `TickerMode(enabled: currentIndex == i, child: ...)` so inactive screens halt animation tickers and do not consume frame budget.
  - **Layer Isolation**: Applied `RepaintBoundary` around the floating dock and navigation actions to decouple dock animations from screen rebuilds. `CardProgressStroke` animated painter is isolated with its own boundary.
  - **Automated Performance Driver**: Implemented `test_driver/perf_test.dart` and `test_driver/perf_test_e2e.dart` measuring frame build and raster times across dock glide, Quick Add transitions, and Home scroll.

- **Phase 3: Responsive & System Insets Audit**:
  - **10-Viewport Responsive Matrix**: Validated all screen sizes from 320x568 up to 1920x1080 across text scale 1.0 and 1.3 with 0 layout overflows (`test/quality_audit_test.dart`: 24/24 passed).
  - **Android 13+ Predictive Back**: Enabled `android:enableOnBackInvokedCallback="true"` in `AndroidManifest.xml` to support modern predictive back navigation gestures without breaking modal sheets.

- **Phase 4: Functional Regression Sweep**:
  - Full automated suite: **333/333 passed** across all 16 test files.
  - Zero functional regressions in To-dos, Academics, Expenses, Habits, Quick Add, and Profile.

- **Phase 5: Security & Backend Hygiene**:
  - **Git Secrets Protection**: Updated `.gitignore` to strictly exclude `.env`, `*.env`, `android/key.properties`, `key.properties`, `*.jks`, `*.keystore`, and performance trace files.
  - **RLS Verification Query**: Created `supabase/checks/rls_check.sql` covering all public tables and the `academic_vault` storage bucket.
  - **Cleartext Traffic Disabled**: Configured `android:usesCleartextTraffic="false"` in `AndroidManifest.xml`.
  - **Deep Link Callback**: Verified OAuth callback schemes (`io.anchor.app://login-callback`).

- **Phase 6: Release Build & Packaging Delivery**:
  - **Release Signing**: Added `android/key.properties.example` template and wired release signing config in `android/app/build.gradle.kts`.
  - **R8 & Resource Shrinking**: Enabled `isMinifyEnabled = true` and `isShrinkResources = true` with comprehensive `android/app/proguard-rules.pro`.
  - **Android Release Binaries**:
    - `build\app\outputs\flutter-apk\app-arm64-v8a-release.apk` (21.7 MB - down from 58.7 MB, 63% reduction)
    - `build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk` (19.4 MB)
    - `build\app\outputs\flutter-apk\app-x86_64-release.apk` (23.1 MB)
    - `build\app\outputs\flutter-apk\app-release.apk` (59.5 MB universal)
    - `build\app\outputs\bundle\release\app-release.aab` (57.1 MB Play Store bundle)
  - **Windows Release Executable**:
    - `build\windows\x64\runner\Release\anchor.exe` (Standalone 98.8 KB executable with complete runtime bundle in `Release/`)
  - **Documentation**: Generated `RELEASE_CHECKLIST.md` at repo root.

---

## Previous Milestones:

### 0. Branding Stage Summary: Complete Brand Identity & Icon Integration

- **Brand Asset Architecture & Generation Pipeline (`tool/generate_brand_assets.py`)**:
  - Deterministic, Pillow-only script that creates all brand assets from source masters without external graphic editors.
  - **Masters (`assets/branding/source/`)**:
    - `anchor_symbol_transparent_1024.png`: transparent glyph master.
    - `anchor_selected_black_on_white_1024.png`: legacy black on white master.
    - `anchor_android_monochrome_1024.png`: Android 13 themed icon layer.
  - **Programmatic Quality & Self-Check Assertions**:
    - Adaptive icon foreground glyph fits strictly inside the 66% circle safe zone (maximum radius 130.10 px $\le 142.56$ px limit).
    - Status bar notification icons (`ic_stat_anchor_*.png`) have pure white RGB `(255, 255, 255)` with variable alpha to prevent Android OS tinting artifacts.
    - Windows ICO (`app_icon.ico`) contains all 9 required resolutions: `[16, 20, 24, 32, 40, 48, 64, 128, 256]`.
    - Idempotent generation: running the script repeatedly yields 100% byte-for-byte identical assets.
  - **Visual Verification Contact Sheet**:
    - Generated `assets/branding/_preview.png` displaying adaptive masks (circle, squircle, rounded square), Android 13 themed preview, notification icon on dark bar, ICO resolutions, light/dark splash, and light/dark tab favicons.

- **Platform-Level Branding Configurations**:
  - **Android**:
    - `android/app/src/main/AndroidManifest.xml`: Set `android:label="Anchor"` and `android:roundIcon="@mipmap/ic_launcher_round"`.
    - Adaptive launcher icon: `res/mipmap-anydpi-v26/ic_launcher.xml` and `ic_launcher_round.xml` referencing `@drawable/ic_launcher_foreground` and `@color/ic_launcher_background` (`#FFFFFF`).
    - Android 13 themed icons: `<monochrome android:drawable="@drawable/ic_launcher_monochrome"/>`.
    - Notification icons: `res/drawable-*/ic_stat_anchor.png` (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi) and configured in `NotificationService` as `@drawable/ic_stat_anchor`.
    - Splash background colors: `#FFFFFF` (light) and `#0E0E10` (dark) matching Flutter canvas first-frame scaffolds.
  - **Windows Desktop**:
    - `windows/CMakeLists.txt`: Set `set(BINARY_NAME "anchor")` to generate `anchor.exe`.
    - `windows/runner/Runner.rc`: Set `CompanyName` ("io.anchor"), `FileDescription` ("Anchor"), `InternalName` ("anchor"), `OriginalFilename` ("anchor.exe"), `ProductName` ("Anchor"), `LegalCopyright` ("Copyright (C) 2026 io.anchor. All rights reserved.").
    - Window Title: `main.cpp` sets window title to `Anchor`.
    - Application Icon: `windows/runner/resources/app_icon.ico` replaced with multi-resolution Anchor icon.
    - Setup Installer: Created `windows/installer/anchor_setup.iss` and PowerShell automated build script `tool/build_windows_installer.ps1`.
  - **Web & Static Landing Presence**:
    - `web/index.html`: Set `<title>Anchor</title>`, `<meta name="theme-color">` for light (`#FFFFFF`) and dark (`#0E0E10`), Open Graph tags, apple-touch-icon, and favicons.
    - `web/manifest.json`: Set name, short_name, theme colors, and icons (any & maskable).
    - `site/`: Self-contained static landing website with responsive layout, light/dark mode support, download buttons, and complete PWA metadata.

- **In-App Branding Widgets (`lib/widgets/brand/anchor_logo.dart`)**:
  - `AnchorMark`: High-performance vector asset rendering `glyph_black.png` tinted via `ColorFilter.mode(palette.textPrimary, BlendMode.srcIn)` with semantic label `Anchor`.
  - `AnchorTile`: Rounded square (radius $0.22 \times \text{size}$) in `cardRaised` with 1 px `border`, containing `AnchorMark` at 56% size.
  - `AnchorWordmark`: Lockup containing `AnchorMark` and lowercase `anchor` in Inter SemiBold with $-0.5$ letter-spacing.
  - `BootScreen` (`lib/screens/boot_screen.dart`): Splash continuation screen with 88 dp centered `AnchorMark`, 400 ms entry motion (`Motion.moment`), 600 ms delayed progress line, and 200 ms cross-fade handoff to auth/home. Respects reduced motion.
  - `AuthScreen`: Replaced legacy "A" monogram with `AnchorTile(size: 72.0)`.
  - `ProfileMenu`: Added `AnchorMark(size: 16.0, color: palette.textSecondary)` to version footer.
  - `FloatingRail`: Displays `AnchorWordmark` on expanded desktop viewports ($\ge 900$ dp) and `AnchorMark(size: 28.0)` on medium viewports.

- **Automated Verification**:
  - `flutter analyze`: **0 issues found** (100% clean).
  - `flutter test test/brand_widget_test.dart`: **16/16 PASSED** (AnchorMark light/dark tinting, AnchorTile 7 accents, BootScreen motion & reduced motion, AuthScreen tile audit, FloatingRail wordmark).
  - `flutter test`: **333/333 PASSED** across all 16 test files.

- **Manual Steps Checklist**:
  1. Google Cloud Console: Set app name to "Anchor" and upload `assets/branding/android/playstore_512.png` on the OAuth consent screen.
  2. Supabase Dashboard: In Auth > URL/branding and email templates, set display name to "Anchor" and configure brand logo URL.
  3. Play Console: Upload `playstore_512.png` and `feature_graphic_1024x500.png` for store listing.
  4. GitHub Repository: Set repository social preview / avatar to `assets/branding/web/og-image.png`.
  5. Windows Installer: Install Inno Setup 6 on a Windows machine and execute `tool/build_windows_installer.ps1`.

---

### 1. Polish Stage 7 Summary: Responsive Matrix, Universal Alignment & Quality Audit

- **Universal Responsive Dock Alignment (`lib/widgets/navigation/floating_dock.dart`)**:
  - **Exact Closed Geometry & Math Formula**: Removed all arbitrary edge clamping (`[84, width - 84]`) which previously caused 52 dp decoupling on Home (slot 0) and Habits (slot 3).
  - Slot Center Formula: `centerX = (position + 0.5) * (totalWidth / 4.0)` ensures identical mathematical alignment for destination slots, pop-out bubble, and the concave notch across every device width.
  - Path Subtraction: `Path.combine(PathOperation.difference, pill, cutout)` naturally blends the notch into the dock's rounded end caps, guaranteeing a continuous closed path with zero edge collisions.
  - Verified across 10 distinct viewport configurations (`360x640`, `390x844`, `412x915`, `600x960`, `768x1024`, `1024x768`, `1280x800`, `1920x1080`, `844x390` landscape, and `717x800` foldable) at both 1.0 and 1.3 text scales with **zero layout overflow**.

- **Programmatic Theme & WCAG Contrast Audit (`test/quality_audit_test.dart`)**:
  - All 7 accent colors (`Iris`, `Jade`, `Ember`, `Saffron`, `Rose`, `Lagoon`, `Plum`) audited across light and dark modes:
    - Graphical elements / badges meet $\ge 3:1$ contrast against background and card surfaces.
    - `ContrastHelper.onAccent` dynamically selects `#FFFFFF` or `#111111` for high-luminance accents (such as Saffron), guaranteeing $\ge 4.5:1$ text contrast.
    - Dark mode surfaces use near-black `#0E0E10` and `#17171A` with higher-luminance dark accent variants.
  - Zero hardcoded colors outside `theme.dart`.

- **Motion Tier & Consistency Audit**:
  | Interaction / Component | Motion Tier | Duration | Curve | Purpose |
  |---|---|---|---|---|
  | Dock Slot Glide | Functional / Subtle | 320 ms | `Curves.easeInOutCubic` | Seamless lateral glide of notch + bubble |
  | Bubble Arrival Pop | Micro-interaction | 180 ms | `Curves.easeOutBack` | 4 dp lift + 6% scale overshoot on arrival |
  | Quick Add Plus Rotation | Functional | 200 ms | `Curves.easeInOut` | 45° rotation into 'X' when modal sheet opens |
  | Pressable Scale | Tap Feedback | 100 ms | `Curves.fastOutSlowIn` | Subtle button compression (scale 0.94) |
  | Keyboard Slide | Adaptive | 200 ms | `Curves.easeInOut` | Dock & Plus slide offscreen on keyboard entry |
  | Habit Completion Flash | Playful Moment | 300 ms | `Curves.easeOut` | Habit cell glow & celebration on check |
  | Milestone Celebrations | Achievement | 500 ms | `Curves.easeOutBack` | Triggered only on: all tasks done, focus session complete, exam marked done |
  - **Reduced Motion**: Respects `MediaQuery.disableAnimations` across all navigation and interactive components, instantly jumping to destination with zero overshoot or delays.

- **Accessibility & Copy Audit**:
  - All interactive controls provide `Semantics` tags (`button: true`, `selected: bool`, `label: String`).
  - Added keyboard activation (`Enter` / `Space`) via `FocusableActionDetector` to `PressableScale` and `ProfileMenu` accent swatches.
  - Desktop keyboard shortcuts: `Ctrl+N` opens Quick Add; `Esc` dismisses modals; Arrow keys navigate the floating rail.
  - Minimum tap targets $\ge 44$ dp everywhere.
  - Prohibited copy words (`successfully`, `please`, `Click here`) removed; sentence case with clean terminal punctuation applied.

- **Automated Verification & Test Suite**:
  - `test/quality_audit_test.dart`: **24/24 PASSED** (Multi-device matrix, theme contrast, reduced motion).
  - `test/floating_dock_polish_test.dart`: **35/35 PASSED**.
  - `test/dock_shape_test.dart`: **18/18 PASSED**.
  - **Total Test Suite (`flutter test`)**: **317 unit, widget, and layout tests** passing across all 15 test files (100% green).
  - `flutter analyze`: **0 issues found** (completely clean).

---

### 2. Polish Stage 2C Summary: Floating Dock Footer (Pop-Out Tabs + Separate Round Plus)

- **Floating Dock Navigation Architecture (`lib/widgets/navigation/`)**:
  - Replaced the Stage 2B notched `BottomAppBar` with a **floating pill-shaped dock** holding the 4 destinations (Home, Academics, Expenses, Habits) and a **separate floating round plus button** to the right.
  - **Zero FABs & Zero BottomAppBar**: Completely removed `FloatingActionButton`, `BottomAppBar`, and `FloatingActionButtonLocation.endDocked` across the entire codebase. Shell navigation add button is a custom `QuickAddButton` with key `quick_add_button`.
  - **Exact Geometry (Compact < 600 dp)**:
    - Anatomy: `[ 16 dp margin ][ DOCK (flex) ][ 12 dp gap ][ PLUS 60 dp ][ 16 dp margin ]` pinned at `12 dp + safe-area bottom offset`.
    - Dock: height 68 dp, corner radius 34 dp, 4 equal slots.
    - Dock surface: `cardRaised` fill, 1 px `border` stroke following the full outline (including the notch), subtle soft shadow in light mode. Opaque surface with `extendBody: true` for underlying scroll content.
    - Quick Add button (`lib/widgets/navigation/quick_add_button.dart`): 60 dp circle, vertically centered on dock, accent fill, `onAccent` 28 dp plus icon, key `quick_add_button`, tooltip and semantics label "Quick add", `PressableScale` (targetScale 0.94). Icon rotates 45° (200 ms) while the Quick Add sheet is open.
    - Inactive destination: 24 dp outlined icon (`textSecondary`), 11 sp label (`textSecondary`, `maxLines: 1`, `FittedBox(scaleDown)`). Entire slot is tap target (>= 48 dp tall).
    - Selected destination: pops out into a **bubble** (diameter 56 dp, center 14 dp above dock top edge, `accentSoft` fill, 2 px `accent` ring, 26 dp filled `accent` icon). Label sits below the bubble in `textPrimary` (medium weight). Thin 4 dp scaffold background gap between bubble and notch edge.
  - **Gliding Concave Notch Geometry (`DockShape` & `DockClipper`)**:
    - Notch circle radius $r = 34$ dp, center at bubble center (14 dp above dock top), cutting ~20 dp deep into the dock.
    - Smooth cubic Bezier S-curve shoulders (~16 dp horizontal span) blending into the dock outline.
    - **Device-Universal Notch Formula**: Exact 1:1 mathematical alignment across every screen width: $centerX = (position + 0.5) \times (width / 4.0)$, with zero arbitrary clamping. The notch is carved directly out of the dock pill via `Path.combine(PathOperation.difference, pill, cutout)` so that `notchApex == bubbleCenter == labelCenter` at all times on every device.
    - Continuous closed path used simultaneously for clipping, 1 px border painting, and shadow.
  - **Motion & Micro-interactions**:
    - **Glide**: Notch and bubble glide sideways together to newly tapped slot in 320 ms (`Curves.easeInOutCubic`).
    - **Icon Cross-Fade**: Bubble icon smoothly cross-fades at midpoint (150 ms). Inactive destination icons fade out on bubble arrival and fade back in on departure.
    - **Arrival Pop**: Bubble lifts 4 dp and settles back with tiny overshoot (180 ms `Curves.easeOutBack`, scale 0.94 to 1.0).
    - **Haptics**: `Haptics.light()` triggered on tab selection.
    - **Reduced Motion**: Respects `MediaQuery.disableAnimations` (instant jump, no pop, instant icon swap).
  - **Responsive & Keyboard Adaptation**:
    - **Content Clearance (`ShellMetrics`)**: `ShellMetrics.contentBottomPadding(context)` dynamically computes total clearance (`dockHeight + dockBottomOffset + safe-area bottom + 16 dp`), consumed by `PageContainer` and scroll views so content is never obscured.
    - **Keyboard Dismiss**: `resizeToAvoidBottomInset: false` on compact shell; dock and plus button slide down smoothly (200 ms) via `AnimatedSlide` when `viewInsets.bottom > 0`.
    - **Short Screens (< 480 dp)**: Dock scales to 56 dp, bubble to 48 dp (12 dp above dock top edge), inactive labels hidden (icons only, labels retained in semantics).
    - **Text Scale Clamping**: Dock text scale clamped to 1.0–1.15 so labels never wrap or clip.
  - **Restyled Floating Navigation Rail (Tablets & Desktop >= 600 dp)**:
    - Floating rounded panel (`lib/widgets/navigation/floating_rail.dart`): radius 28, `cardRaised` fill, 1 px `border`, inset 12 dp from window edge, vertically centered.
    - 4 destinations stacked vertically with vertically sliding bubble (same 320 ms glide and pop, no notch).
    - Leading Quick Add button: 60 dp circle on medium, extended pill with "Add" label on expanded (>= 900 dp). Key `quick_add_button`.
    - Full keyboard navigation on Windows: Up/Down arrow keys move focus, Enter/Space activates destination, visible focus ring. `Ctrl+N` opens Quick Add; `Esc` dismisses it.
- **Tokens & Theming**:
  - 100% token-based styling via `context.palette` (`cardRaised`, `border`, `accent`, `accentSoft`, `onAccent`, `textPrimary`, `textSecondary`, `background`).
  - Added `bool get isDark => ContrastHelper.relativeLuminance(background) < 0.2;` to `AppPalette`.
- **Files Created**:
  - `lib/widgets/navigation/floating_dock.dart`
  - `lib/widgets/navigation/quick_add_button.dart`
  - `lib/widgets/navigation/floating_rail.dart`
  - `test/dock_shape_test.dart`
  - `test/floating_dock_polish_test.dart`
- **Files Modified**:
  - `lib/core/constants/dimens.dart`
  - `lib/core/constants/theme.dart`
  - `lib/core/utils/responsive.dart`
  - `lib/widgets/responsive/page_container.dart`
  - `lib/screens/main_shell.dart`
  - `lib/screens/home/widgets/tomorrow_section.dart`
  - `lib/screens/home/widgets/academic_radar_slot.dart`
  - `lib/screens/academics/widgets/add_assignment_sheet.dart`
  - `lib/screens/academics/widgets/add_exam_sheet.dart`
  - `lib/screens/expenses/widgets/add_transaction_sheet.dart`
  - `test/add_buttons_audit_test.dart`
  - `test/navigation_shell_test.dart`
  - `test/expenses_widget_test.dart`
  - `test/expenses_polish_test.dart`
  - `TEST_SCRIPT.md`
  - `PROGRESS.md`
- **Automated Verification & Test Metrics**:
  - `test/dock_shape_test.dart`: **18/18 PASSED**.
  - `test/floating_dock_polish_test.dart`: **35/35 PASSED**.
  - `test/add_buttons_audit_test.dart`: **8/8 PASSED**.
  - `test/navigation_shell_test.dart`: **6/6 PASSED**.
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all dark surfaces and WCAG contrast verified).
  - **Total Test Suite (`flutter test`)**: **287 unit, widget, and layout tests** passing across all files (100% green).
  - `flutter analyze`: **0 issues found** (completely clean).

---

### 2. Polish Stage 2B Summary: Remove Workout + Global Quick Add Button

- **Supabase Database Migration (`supabase/migrations/005_drop_workout.sql`)**:
  - Drops `workout_exercises` and `workout_days` tables with `cascade`.
  - Removes associated indexes, triggers, and RLS policies cleanly and permanently.
  - Active schema now consists of exactly 12 core tables (Auth, Profiles, Todos, Idle Prompts, Subjects, Modules, Chapters, Academic Items, File Vault, Expense Settings, Expense Transactions, Expense Month Summaries, Habits, Habit Logs).

- **Complete Workout Module Removal**:
  - Completely removed `lib/screens/workout/` (screen, `AddExerciseSheet`, `EditSplitDialog`).
  - Completely removed models `lib/models/workout_day.dart` and `lib/models/workout_exercise.dart`.
  - Completely removed providers `lib/providers/workout_providers.dart`.
  - Completely removed `WorkoutStripSlot` from `lib/screens/home/widgets/workout_strip_slot.dart`.
  - Deleted obsolete test files `test/workout_widget_test.dart` and `test/workout_unit_test.dart`.
  - Removed workout references from `lib/main.dart` and all remaining providers/widgets.

- **Main Navigation Shell & Global Quick Add Button (`lib/screens/main_shell.dart`)**:
  - The application now has exactly 4 tabs: `Home` (0), `Academics` (1), `Expenses` (2), `Habits` (3).
  - **Reversed FAB Rule**: The shell now owns **exactly ONE FloatingActionButton** (`heroTag: 'quick_add'`) in the entire app. Individual pages own zero FABs.
  - **Compact (< 600 dp)**: Notched `BottomAppBar` with `CircularNotchedRectangle()` and `notchMargin: 6.0`. 4 destinations share the left portion evenly (flex 1, min 64 dp); right ~88 dp is reserved for the docked FAB at `FloatingActionButtonLocation.endDocked`. Selected state styled with `accentSoft` pill and accent icon/label.
  - **Medium & Expanded (>= 600 dp)**: Left `NavigationRail` with 4 destinations. The Quick Add button sits as the `leading` item: 48–56 dp round circle on medium; extended pill with plus icon and "Add" label on expanded (>= 900 dp).
  - **FAB Animation & Feedback**: 56 dp circle, accent fill, `onAccent` plus icon, 1px background ring border, `PressableScale` tap bounce, and plus icon rotates 90° smoothly (150 ms) while the Quick Add sheet is open.
  - **Global Desktop Shortcuts**: `Ctrl+N` opens the Quick Add modal from anywhere; `Esc` closes it (or triggers the dirty discard confirmation dialog).
  - **Bottom Clearance**: `PageContainer` default bottom clearance ensures content is never obscured by the notched bar on compact mobile, and `MonthlyLedgerTab` includes explicit bottom scroll padding.

- **Shared Form Bodies & Quick Add System (`lib/widgets/quick_add/`)**:
  - `lib/widgets/quick_add/widgets/date_picker_chips.dart`: Segmented chip control (`Today | Tomorrow | Pick date`) for clean, quick date selection.
  - Shared forms extracted for reuse across full sheets and Quick Add:
    - `lib/widgets/quick_add/forms/todo_form_body.dart`: Title field and date picker chips.
    - `lib/widgets/quick_add/forms/assignment_form_body.dart`: Title field, subject dropdown, and date picker chips. Preserves test keys.
    - `lib/widgets/quick_add/forms/exam_form_body.dart`: Title field, subject dropdown, and date picker chips. Preserves test keys.
    - `lib/widgets/quick_add/forms/transaction_form_body.dart`: Centered amount field, 3-way toggle (Spent / Received / Savings), category chip wrap, and notes field.
    - `lib/widgets/quick_add/forms/habit_today_checklist.dart`: Quick checkoff list of today's active habits with icons, streaks, and checkboxes. Contains **zero text inputs and zero creation controls**; empty state displays an "Open Habits" button that closes the sheet and switches to the Habits tab.
  - Thin wrappers maintained for page-specific sheets: `AddTodoSheet`, `AddAssignmentSheet`, `AddExamSheet`, and `AddTransactionSheet`.

- **Adaptive Quick Add Sheet (`lib/widgets/quick_add/quick_add_sheet.dart`)**:
  - Opens via `showAdaptiveSheet`: bottom sheet on compact (< 600 dp, max height 90%, draggable, keyboard-aware), centered dialog (max width 480 dp) on medium/expanded (>= 600 dp).
  - **Smart Default (`quickAddContextProvider`)**: Auto-selects the initial type chip matching the active context:
    - Home tab -> `To-do`
    - Academics tab (Syllabus or Assignments segment) -> `Assignment`
    - Academics tab (Exams segment) -> `Exam`
    - Expenses tab -> `Expense`
    - Habits tab -> `Habit`
  - **Title Preservation**: Preserves title when switching between To-do, Assignment, and Exam chips.
  - **4-Second Undo SnackBar**: Submitting stays on the current tab and displays an Undo SnackBar (`Added to to-do`, `Assignment added`, `Exam added`, `Expense logged`). Notifiers are safely captured prior to popping the modal to prevent unmounted `ref` errors.
  - **Dirty Discard Confirmation**: If dismissed via close icon, tap outside, or `Esc` while text has been typed, prompts "Discard this entry?" with Keep Editing / Discard options.

- **Files Created**:
  - `supabase/migrations/005_drop_workout.sql`
  - `lib/core/utils/expense_utils.dart`
  - `lib/widgets/quick_add/quick_add_sheet.dart`
  - `lib/widgets/quick_add/widgets/date_picker_chips.dart`
  - `lib/widgets/quick_add/forms/todo_form_body.dart`
  - `lib/widgets/quick_add/forms/assignment_form_body.dart`
  - `lib/widgets/quick_add/forms/exam_form_body.dart`
  - `lib/widgets/quick_add/forms/transaction_form_body.dart`
  - `lib/widgets/quick_add/forms/habit_today_checklist.dart`
  - `test/quick_add_test.dart`
  - `test/expenses_polish_test.dart`

- **Files Deleted**:
  - `lib/screens/workout/workout_screen.dart`
  - `lib/screens/workout/widgets/add_exercise_sheet.dart`
  - `lib/screens/workout/widgets/edit_split_dialog.dart`
  - `lib/models/workout_day.dart`
  - `lib/models/workout_exercise.dart`
  - `lib/providers/workout_providers.dart`
  - `lib/screens/home/widgets/workout_strip_slot.dart`
  - `test/workout_widget_test.dart`
  - `test/workout_unit_test.dart`

- **Automated Guard & Test Metrics**:
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all dark surfaces and WCAG contrast verified).
  - `test/quick_add_test.dart`: **16/16 PASSED**.
  - `test/navigation_shell_test.dart`: **6/6 PASSED**.
  - `test/add_buttons_audit_test.dart`: **8/8 PASSED**.
  - `test/home_widget_test.dart`: **3/3 PASSED**.
  - `test/academics_widget_test.dart`: **4/4 PASSED**.
  - `test/expenses_widget_test.dart`: **7/7 PASSED**.
  - `test/expenses_polish_test.dart`: **11/11 PASSED**.
  - `test/habits_widget_test.dart`: **5/5 PASSED**.
  - `test/habits_polish_test.dart`: **11/11 PASSED**.
  - **Total Test Suite (`flutter test`)**: **234 unit, widget, and guard tests** passing with 0 failures.
  - `flutter analyze`: **0 issues found** (clean).

---

### 2. Polish Stage 6 Summary: Expenses & Workout (+ Home Workout Strip)

- **Pure Helpers & Utilities (`lib/core/utils/expense_workout_utils.dart`)**:
  - `SpendingTone getSpendingTone(double spent, double allowance)`: Budget tone thresholds (<75% accent, 75-100% warning, >100% danger). Zero/unset allowance returns accent tone.
  - `String getSpendingCaption(double spent, double allowance)`: Formats budget state, e.g. "₹1,200.00 of ₹5,000.00 spent" or "Over budget by ₹500.00".
  - `IconData getExpenseCategoryIcon(String category, [String? txType])`: Deterministic Material icon per category (`restaurant_outlined`, `directions_bus_outlined`, `school_outlined`, `fitness_center_outlined`, `person_outline`, `category_outlined`, and `savings_outlined` for savings transfers).
  - `String formatDayHeader(DateTime txDate, [DateTime? relativeTo])`: Sticky-style day header labels (`Today`, `Yesterday`, `EEE, d MMM`) calculated safely across midnight boundaries.
  - `double calculateDayNetSpend(List<ExpenseTransaction> txs)`: Net cash outflow/inflow computation per calendar day.
  - `String formatDayNetSpend(double net, {bool includePrefix = true})`: Formatted net spend with signed currency (`Net: -₹X` or `Net: +₹X`).
  - `List<DayTransactionGroup> groupTransactionsByDay(List<ExpenseTransaction> txs, [DateTime? relativeTo])`: Groups transactions by calendar day descending with precalculated net spend.
  - `int getWorkoutCompletedCount(List<WorkoutExercise> exercises, int todayWeekday)` and `double getWorkoutProgress(...)`: Math helpers for workout checklists.
  - `bool shouldTriggerWorkoutAchievement(...)`: Pure transition detector firing strictly once when the last exercise of today is completed.

- **Expenses 4-Metric Header & Spending Bar (`lib/screens/expenses/widgets/expense_metrics_header.dart`)**:
  - 4 metrics formatted with `AppCard`, tabular figures, and `CountUpText` (300 ms): Monthly Allowance (editable via `EditAllowanceDialog`), Spent This Month, Remaining Balance (prominent card with `accentSoft` when positive, `dangerSoft` when negative), and Savings Locker (accumulated total savings).
  - Layout adapts smoothly: 1 row of 4 on medium/expanded (>= 600 dp), 2x2 grid on compact (< 600 dp).
  - Spending progress bar directly underneath with `AnimatedProgressBar` using budget tones (accent < 75%, warning 75-100%, danger > 100% with `Over budget by ₹X` caption).
  - Zero/unset allowance presents responsive inline nudge banner with "Set allowance" button (`set_allowance_nudge_button`) that stacks adaptively on narrow mobile widths (< 450 dp) to prevent text wrapping explosions.
  - Active in current month only; past closed months display read-only snapshot.

- **Month Navigation & Tabs (`lib/screens/expenses/expenses_screen.dart`)**:
  - Segmented toggle between `Monthly ledger` and `History` with 200 ms cross-fade (`AnimatedSwitcher`).
  - Compact month selector pill with prev/next arrows and `CURRENT` badge.

- **Itemized Ledger (`lib/screens/expenses/widgets/monthly_ledger_tab.dart`)**:
  - Transactions grouped by calendar day descending with sticky header displaying day label and net spend.
  - Transaction row: category icon in `accentSoft` rounded square, 1-line ellipsis title, category `Tag`, signed amount (`-₹250` textPrimary, `+₹500` success, `₹300` savings with piggy bank icon), and formatted time of day.
  - Swipe-to-delete (`Dismissible`) with danger background, 4-second Undo SnackBar (`restoreTransaction`), and hover/desktop delete button.
  - Deleting a `saved` transaction decrements `total_savings` via `adjustSavings(-amount)`; undo restores both transaction and savings.
  - Read-only for past closed months with snapshot summary card (`closed_month_snapshot_card`).
  - Empty state with clear messaging (`No transactions this month` / `Log your first one to start tracking.`).

- **Log Transaction Sheet (`lib/screens/expenses/widgets/add_transaction_sheet.dart`)**:
  - Shortened transaction type toggle labels (`Spent`, `Received`, `Savings`; caption/tooltip "Move to savings" when selected) to eliminate wrapping on 360 dp mobile devices.
  - Centered 28sp amount field with rupee prefix `₹` and numeric keyboard.
  - Category chips with icons in wrapping layout.
  - Submit button disabled until valid amount entered.
  - Strict form isolation (only transaction fields).

- **Expenses History Tab (`lib/screens/expenses/widgets/expenses_history_tab.dart`)**:
  - Closed month `AppCard` items displaying spent, received, saved, and remainder as tabular stat rows.
  - Mini progress bar of spent vs allowance with percentage badge.
  - Tapping opens the read-only ledger for that month.
  - Empty state: "History appears after your first month closes."

- **Workout Screen (`lib/screens/workout/workout_screen.dart`)**:
  - Day selector: 7 weekday pills `Mon … Sun`, today dot, exercise tick-dot, and rest-day moon icon (`Icons.bedtime_outlined`).
  - Split header card with inline edit dialog (`EditSplitDialog`), `3 / 5 done` progress bar on today, and exercise count on other days.
  - Checkable exercise cards with 22dp `AnimatedCheckbox`, sets/reps as `accentSoft` chip, and quiet delete.
  - Off-today checkboxes are visibly disabled with tooltip ("You can only check off today's exercises").
  - Completed rows dim and animate to bottom (250 ms).
  - Achievement moment: pulse ring + `Haptics.success()` triggers strictly once when the last exercise of today is checked.
  - Strict form isolation: `+ Add Exercise` opens `AddExerciseSheet` with name and sets/reps fields only.
  - Responsive 2-column layout on expanded screens (>= 900 dp): vertical day list on left, details on right.

- **Home Workout Strip (`lib/screens/home/widgets/workout_strip_slot.dart`)**:
  - Restyled as `AppCard` with `Today: {splitTitle}`, `3 / 5` chip, slim progress bar, and compact checkable rows synchronized via shared `workoutExercisesProvider`.
  - Empty state with text button that navigates directly to the Workout tab via `mainNavIndexProvider`.
  - Rest days display split title and rest message cleanly.

- **Main Navigation Shell (`lib/screens/main_shell.dart`)**:
  - Added `MainNavIndexNotifier` and `mainNavIndexProvider` allowing cross-tab programmatic navigation from Home cards to destination tabs.

- **Automated Guard & Test Metrics**:
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all dark surfaces and WCAG contrast verified).
  - `test/expenses_workout_polish_test.dart`: **16/16 PASSED** (tone thresholds, caption formatting, day grouping, swipe delete & savings undo, workout progress & single achievement trigger, 360 dp form isolation, and responsive layouts at 360x640, 800x1000, 1280x800 with text scale 1.3).
  - `test/expenses_widget_test.dart`: **7/7 PASSED**.
  - `test/workout_widget_test.dart`: **8/8 PASSED**.
  - `test/navigation_shell_test.dart`: **6/6 PASSED**.
  - Total test suite: **241 unit, widget, and guard tests** passing across the codebase with 0 failures.
  - `flutter analyze`: **0 issues found** (clean).

---

### 2. Polish Stage 5 Summary: Habits (Playful Redesign)

- **Database Migration (`supabase/migrations/004_habit_icon.sql`)**:
  - Idempotent migration: `alter table public.habits add column if not exists icon text not null default 'check_circle';`.
  - Runs multiple times safely without errors.

- **Habit Icons Catalog (`lib/core/constants/habit_icons.dart`)**:
  - 24 curated Material icon keys: `check_circle`, `fitness_center`, `menu_book`, `water_drop`, `self_improvement`, `code`, `bedtime`, `directions_run`, `restaurant`, `school`, `edit_note`, `savings`, `music_note`, `brush`, `language`, `spa`, `directions_bike`, `wb_sunny`, `no_food`, `phone_disabled`, `timer`, `favorite`, `psychology`, `cleaning_services`.
  - Automatic fallback to `check_circle` for any unknown key.
  - Exposes `allKeys` for consistent UI enumeration.

- **Add & Edit Habit Sheet (`lib/screens/habits/widgets/add_habit_sheet.dart`)**:
  - Contextual sheet for creating a new habit or editing an existing habit.
  - Strict field isolation: contains ONLY the title field and the 24-icon picker grid.
  - Icon picker items feature tap bounce animation (`PressableScale`), `palette.accentSoft` background, and `palette.accent` border when selected.
  - Form preserves keys `add_habit_title_field` and `create_habit_button`.

- **Habit Cards (`lib/screens/habits/widgets/habit_card.dart`)**:
  - Built with `AppCard` (radius 16, border).
  - 44dp leading icon in `palette.accentSoft` rounded square with bounce (6dp up and back) and tilt (0.08 rad) animation on today tick.
  - Title (max 2 lines) with mini 7-day strip ending today (12dp boxes, pre-creation days subtle, done in accent, missed outlined, today accented).
  - Streak chip with flame icon, tabular figures, and roll-up transition.
  - **Milestone Detection (7, 30, 100 days)**: Fires strictly on user-initiated tick transition; flame chip scales up playfully (`_pulseScale`), and an inline `X-day streak!` badge appears for 4s and fades out. Never replays on rebuild or relaunch.
  - Trailing 32dp playful `AnimatedCheckbox` with radiating dots painter (6-8 accent dots fading over 450ms).
  - Quiet snappy reversal on un-ticking (no dots).
  - Long-press and desktop options menu for edit and delete (`delete_habit_${habit.id}`).

- **Monthly Heatmap (`lib/screens/habits/widgets/monthly_heatmap.dart`)**:
  - Replaces the old horizontal-scrolling matrix completely with a calendar-style Mon–Sun grid (zero horizontal scroll).
  - Month navigation with limits: bounded between the earliest habit creation month and the current month.
  - Filter chips `All Habits | <habit items>` with smooth crossfade of cell colors.
  - 5 intensity tiers: none (outline), 1–33% (25% accent), 34–66% (50% accent), 67–99% (75% accent), 100% (solid accent with `onAccent` text).
  - Today cell highlighted with accent ring; future cells dim and inert.
  - Tapping past or today cells opens `DayLogSheet` to correct forgotten logs with instant state update.
  - Cell entrance staggered via `FadeSlideIn`.
  - Legend row below grid (`Less ▢▢▢▢▢ More`).

- **Monthly Reality Report Card (`lib/screens/habits/widgets/monthly_reality_report_card.dart`)**:
  - 3 `StatChip` cards: Completions (check), Missed days (calendar-x), Rebounds (trending-up).
  - Tabular figure count-up animations via `CountUpText` (400ms duration).
  - Rule-based neutral summary text below (e.g. `You bounced back 3 times this month.`).

- **Weekly Report Tab (`lib/screens/habits/widgets/weekly_report_tab.dart`)**:
  - Mon–Sun week navigator bounded against the future.
  - **Summary Hero Card**: 120dp completion ring custom painter, count-up percentage, `X of Y check-ins`, `Perfect days: N`, and week-over-week comparison chip.
  - **Daily Bars**: 7 vertical bars Mon–Sun with weekday letters, today highlighted, future days as faint empty slots, and best day accent dot.
  - **Insight Chips**: `Best day: Tue`, `Weakest day: Fri` (hidden if < 3 eligible days), `Longest streak: <Habit> Zd`.
  - **Per-Habit Cards**: Icon, name, completion ring, 7-cell Mon–Sun strip, stats row (`Missed`, `Rebounds`, `Streak`), and 6-week trend sparkline custom painter.

- **Responsive Layout**:
  - Compact (< 600 dp): single column, zero overflow at text scale 1.3.
  - Medium (600–899 dp): single column with wider margins, heatmap cells cap at 44dp.
  - Expanded (>= 900 dp): 2 columns (Overview: cards left, heatmap + reality right; Weekly report: hero + bars + insights left, per-habit cards right).

- **Testing & Verification**:
  - `flutter analyze`: **0 issues found**.
  - Full test suite: **225 tests passing across 22 test files** (including 11 new tests in `test/habits_polish_test.dart` and all existing unit/widget/guard tests).
  - Guard tests verified: zero hardcoded colors, dark surfaces verified, WCAG contrast compliant.

---

- **Flutter Multi-platform Architecture**:
  - Configured for Android (`io.anchor.app`, singleTask launchMode, deep link intent filters, exact alarms & boot receiver, open_filex FileProvider), Windows Desktop ("Anchor" window and binary name, `io.anchor.app` custom protocol handler, single-instance forwarding via Win32 messages), and Web preview.
  - Complete, end-to-end dark theme foundation in `lib/core/constants/theme.dart`: `AppPalette` (`ThemeExtension<AppPalette>`) with 22 tokens (`background`, `card`, `cardRaised`, `border`, `textPrimary`, `textSecondary`, `textMuted`, `accent`, `accentSoft`, `onAccent`, `selectedFill`, `onSelected`, `disabledForeground`, `disabledFill`, `scrim`, `success`, `successSoft`, `warning`, `warningSoft`, `danger`, `dangerSoft`, `onDanger`).
  - Strict mathematical WCAG AA contrast ratio compliance ($\ge 4.5:1$ for body text and `onAccent` against all 7 accents in both brightness modes; $\ge 7:1$ for primary text on backgrounds and cards).
  - 7 user-selectable accents: `iris`, `jade`, `ember`, `saffron`, `rose`, `lagoon`, `plum`.
  - Android splash and launch backgrounds (`launch_background.xml`, `values/colors.xml`, `values-night/colors.xml`) eliminating white launch flash in dark mode.
  - Windows Desktop titlebar and background sync via `window_manager` in `ThemeController.updateDesktopWindow`.
  - Offline bundled font: official Inter font family (`Inter-Regular`, `Inter-Medium`, `Inter-SemiBold`) under `assets/fonts/` with tabular figures support for all numeric data displays.
  - Responsive layout framework: `Breakpoints` and `SizeClass` (compact < 600 dp, medium 600–899 dp, expanded >= 900 dp). Centered `PageContainer` (max width 1100 dp, horizontal padding 16 / 24 / 32 dp).
  - Adaptive root navigation in `MainShell`: compact (< 600 dp) uses bottom `NavigationBar`; medium (600–899 dp) uses compact `NavigationRail`; expanded (>= 900 dp) uses extended `NavigationRail` with "Anchor" header.
  - Desktop window constraints: minimum window size 360 x 600 via `window_manager`, text scale clamped to 0.85–1.3.
  - Motion kit: `Motion` tokens (`snap`, `base`, `moment`, `playful`), reduced-motion guard, and Android-guarded haptics.
  - Centralized lifecycle observer in `MainShell`: runs rollover engine, past exam cleanup, monthly expense reset, and data refreshes on launch and resume without racing.

- **One-Shot End-to-End Dark Mode Sweep**:
  - **Zero Hardcoded Colors**: Verified by automated test guard `test/guards/no_hardcoded_colors_test.dart` that 100% of `.dart` files outside `theme.dart` have zero hardcoded colors (`Color(0x...)`, `Color.fromARGB`, `Color.fromRGBO`, `Colors.<except transparent>`, legacy `AppColors`, or `ThemeData.light/dark`).
  - **Zero Ad-hoc Brightness Checks**: No `if (isDark)` branches outside `theme.dart`. All styling flows strictly from `context.palette` and Material 3 component themes.
  - **Scaffold Leaks Sealed**: All screens (Auth, Home, Academics, Expenses, Habits, Workout) omit `backgroundColor` or use theme inheritance, eliminating pure white page backgrounds in dark mode.
  - **Card & Surface Hierarchy**: All cards render `palette.card` (`#17171A`), raised surfaces/sheets render `palette.cardRaised` (`#1E1E22`), and background renders `#0E0E10`.
  - **Segmented Controls & Chips**: Unified across Academics, Expenses, Habits, and Workout. Track is `palette.card`, border `palette.border`. Selected segment is `palette.selectedFill` (`palette.accent` in dark mode, `#111111` in light mode) with legible `palette.onSelected` text.
  - **Dialogs & Bottom Sheets**: All modal sheets and alert dialogs inherit dark surface background, hairline borders, and correct primary/secondary text hierarchy.
  - **Loading Spinners**: All `CircularProgressIndicator` instances use `palette.accent` or `palette.onAccent`, completely eliminating dark/black dots on dark backgrounds.
  - **Double Plus Sign Regression Fixed**: Cleaned button text and action chips across the entire app so `Icon(Icons.add)` is paired only with text (e.g. `Subject`, `Log Transaction`, `New Habit`, `Add Exercise`), never with redundant `+` in both icon and label.
  - **100% Light Mode Fidelity**: All light mode values and appearances remain completely untouched. Light mode golden visual output is 100% identical.

- **Automated Guard Tests**:
  - `test/guards/no_hardcoded_colors_test.dart`: Scans entire `lib/` directory recursively and asserts zero color violations.
  - `test/guards/dark_surfaces_test.dart`: Pumps Home, Academics (3 segments), Expenses (2 tabs + sheet), Habits (2 tabs + sheet), Workout (+ sheet), ProfileMenu in dark mode, asserting surface luminance $< 0.1$, contrast $\ge 4.5:1$, and smooth live theme switching between light, dark, and custom accents.
  - Test suite: **196 unit, widget, and guard tests** passing cleanly with 0 failures and 0 analyzer warnings.

- **Stage 1: Foundation, DB Schema & Google OAuth**:
  - Full Supabase migration script (`supabase/migrations/001_init.sql`) defining all 14 tables, UUID PKs, cascading foreign keys, performance indexes, and the private `academic_vault` storage bucket with path-scoped RLS policies.
  - Google OAuth sign-in flow with custom URL scheme callback handling on Android and Windows Desktop. Missing configuration diagnostic screen.

- **Stage 2: Home Screen, Carry-Over To-Dos & Kill Idle Time**:
  - `todosProvider`: to-do CRUD with optimistic updates.
  - Idempotent `RolloverService`: rolls overdue uncompleted tasks to today with `rollover_count += daysMissed` on app launch and resume.
  - Kill Idle Time: Top banner locked until all today's tasks are completed. Unlocks 15:00 focus challenge timer with custom challenge pool management.
  - Quick-add inline input and `AddTodoSheet` containing only to-do fields.

- **Stage 3: Academics & Notifications**:
  - 3-level syllabus tree: Subjects -> Modules -> Chapters.
  - Scoped horizontal subject chips bar (exclusively on Syllabus tab).
  - Segmented toggle: **Syllabus | Assignments | Exams**.
  - `AcademicRadarSlot` on Home displaying urgent assignments (next 7 days) and upcoming exams (next 14 days).
  - Notification reminders (Android-only, safe no-op on Windows/web): 21:00 on `due_date - 1` for assignments; 08:00 on `due_date - 3` for exams.
  - `ExamCleanupService`: automatically deletes past exams with `due_date < today`.

- **Stage 4: Chapter File Vault**:
  - Multi-platform file picker (`pdf, ppt, pptx, doc, docx, txt, xls, xlsx, png, jpg, jpeg`).
  - Storage bucket `academic_vault` at `{user_id}/{chapter_id}/{file_name}`.
  - Local caching with offline status badge (`Cached Offline` vs `Cloud Only`).
  - Tap-to-open delegates directly to native OS viewer via `open_filex`.

- **Stage 5: Expenses (Allowance Ledger, Rollover & History)**:
  - 4-metric header: Monthly Allowance, Spent This Month, Remaining Balance, Savings Locker.
  - Segmented toggle: **Monthly Ledger | History**.
  - `ExpenseResetService`: multi-month gap traversal, pure `computeMonthClose`, positive remainder transferred to `total_savings` (Savings Locker).
  - Itemized transactions (Spent, Received, Saved). Read-only past months ledger and permanent history list.

- **Stage 6: Habits (Daily Matrix, Streaks & Weekly Report)**:
  - Pure calculation engine (`StreakUtils`): `currentStreak`, `missedDays`, `rebounds`, `weekStats`, `monthStats`, `dayStatus`.
  - Segmented toggle: **Overview | Weekly Report**.
  - Daily habit rows with one-tap today toggle and immediate streak update. Idempotent upsert/delete against `UNIQUE(habit_id, log_date)`.
  - Monthly consistency matrix (1..daysInMonth) with fixed habit column, scrollable day cells, tappable past cells to fix forgotten logs, inert future cells, and aggregate row.
  - Monthly Reality Report Card: Completions, Streak Breaks, Rebounds.
  - Weekly Report tab: Mon–Sun week navigator (future bounded), per-habit cards with 7-cell strip, and overall weekly summary.

- **Stage 7: Workout, Home Workout Strip & Final Hardening**:
  - 7 weekday tabs (Mon..Sun, 1=Mon..7=Sun), defaulting to today's weekday.
  - Editable split header per weekday (`EditSplitDialog`), creating `workout_days` lazily.
  - Exercise checklist: exercise name + sets/reps string, checkbox, delete icon.
  - **Today-only toggling rule**: checkbox is toggleable ONLY when viewing today's weekday tab; on other days it is display-only (disabled), preventing accidental logs on the wrong day.
  - Natural daily reset: checked state is derived from `last_completed_date == today`. Resets naturally each morning without background jobs. Templates are never deleted automatically.
  - `AddExerciseSheet`: strict page-specific add control containing ONLY exercise name and sets/reps.
  - `WorkoutStripSlot` (Home screen): displays `Today: {splitTitle}` and today's exercise checklist, synchronizing in real time with the Workout tab via shared Riverpod providers.
  - Add-button audit: verified that each page's add control opens only its own form and that zero FAB exists in `MainShell`.
  - Test suite: **157 unit and widget tests** passing across all modules.

---

### 2. Files Added & Changed in Stage 7

#### Files Added
- `lib/screens/workout/widgets/add_exercise_sheet.dart` - Modal sheet with strictly exercise name and sets/reps fields.
- `lib/screens/workout/widgets/edit_split_dialog.dart` - Dialog for setting or editing split title per weekday.
- `test/workout_unit_test.dart` - Unit tests for serialization, natural daily reset, and date derivation.
- `test/workout_widget_test.dart` - Widget tests for 7 weekday tabs, split header editing, today-only toggling rule, delete confirmation, and Home strip real-time sync.
- `test/add_buttons_audit_test.dart` - Full add-button audit asserting page-specific isolation across all 7 pages and zero FAB in `MainShell`.
- `TEST_SCRIPT.md` - Complete numbered end-to-end manual test script covering all 7 stages.

#### Files Modified
- `lib/providers/workout_providers.dart` - Full implementation of `workoutDaysProvider`, `workoutExercisesProvider`, `selectedWeekdayProvider`, and derived providers.
- `lib/screens/workout/workout_screen.dart` - Full 7-day tabbed Workout screen with editable split header and today-only interactive checklist.
- `lib/screens/home/widgets/workout_strip_slot.dart` - Replaced placeholder with live, synchronized today's workout card.
- `lib/screens/main_shell.dart` - Wired workout providers refresh into background sync.
- `test/navigation_shell_test.dart` - Updated tab switching assertion to match live Workout screen.
- `SETUP.md` - Enhanced with release build commands, platform caveats, and known v1 limitations.

---

### 3. Polish Stage 1 Deliverables (Theme Engine, Motion Kit, Responsive Foundation)

#### Files Added & Created
- `lib/core/constants/dimens.dart`: 4-point spacing scale (`space4`..`space48`), radii (`radiusSm` 8, `radiusMd` 12, `radiusLg` 16, `radiusXl` 20), hairlines, touch targets (44 dp).
- `lib/core/constants/motion.dart`: Motion tokens (`snap` 150ms, `base` 250ms, `moment` 400ms, `playful` 450ms; `standard`, `emphasized` curves; `Motion.duration` respecting reduced motion).
- `lib/core/utils/haptics.dart`: Safe Android-only haptic feedback (`light()`, `success()`).
- `lib/core/utils/responsive.dart`: Material 3 `SizeClass` (compact < 600 dp, medium 600-899 dp, expanded >= 900 dp), `Breakpoints` helpers.
- `lib/widgets/motion/pressable_scale.dart`: Micro-interaction scaling tap feedback (0.97 in 100ms).
- `lib/widgets/motion/animated_checkbox.dart`: Custom animated checkbox with fill expansion and check stroke draw-in.
- `lib/widgets/motion/animated_progress_bar.dart`: Slim progress bar with animated value transitions in `Motion.base`.
- `lib/widgets/motion/count_up_text.dart`: Number animation with tabular figures support.
- `lib/widgets/motion/fade_slide_in.dart`: Fade + 8 dp slide up entrance animation for cards and staggered list items.
- `lib/widgets/motion/pulse_ring.dart`: One-shot soft accent ring pulse for achievement moments.
- `lib/widgets/motion/collapse_on_remove.dart`: Smooth size + fade collapsing on list item removal.
- `lib/widgets/responsive/page_container.dart`: Centers page content with max width (1100 dp) and size-class responsive padding.
- `lib/widgets/responsive/responsive_builder.dart`: Builder providing current `SizeClass`.
- `lib/widgets/responsive/adaptive_columns.dart`: 1-column layout on compact/medium and multi-column on expanded.
- `lib/widgets/responsive/adaptive_grid.dart`: Adaptive grid using `SliverGridDelegateWithMaxCrossAxisExtent`.
- `lib/widgets/responsive/adaptive_sheet.dart`: `showAdaptiveSheet()` (bottom sheet on compact, centered modal dialog on desktop/tablet).
- `lib/widgets/app_card.dart`: Polished card container (`palette.card`, hairline `palette.border`, radius 12).
- `lib/widgets/section_header.dart`: Section header with title, optional count badge, and optional trailing action.
- `lib/widgets/tag.dart`: Small pill badge for categories, subjects, or status chips.
- `lib/widgets/stat_chip.dart`: Compact metric card displaying icon, prominent tabular value, and label.
- `lib/widgets/skeleton_box.dart`: Subtle pulsing shimmer placeholder for loading states.
- `assets/fonts/Inter-Regular.ttf`, `Inter-Medium.ttf`, `Inter-SemiBold.ttf`: Offline bundled font assets.
- `test/theme_unit_test.dart`: Contrast engine tests, lerp interpolation test, theme persistence test, responsive breakpoint classification tests.
- `test/motion_widgets_test.dart`: Widget tests for all motion kit components and shared polished widgets.

#### Files Modified
- `pubspec.yaml`: Added `shared_preferences: ^2.5.6`, `window_manager: ^0.4.3`, and bundled `Inter` fonts.
- `lib/core/constants/theme.dart`: Full token theme engine (`AppPalette`, `AppAccent` with 7 accents, `ContrastHelper`, `buildTheme`, `ThemeController`).
- `lib/widgets/empty_state.dart`: Restyled with `accentSoft` circle, `palette.accent` icon, sentence-case copy.
- `lib/widgets/error_state.dart`: Restyled with `palette.dangerSoft` circle and tokens.
- `lib/widgets/loading_state.dart`: Restyled with `palette.accent` indicator and tokens.
- `lib/screens/main_shell.dart`: Responsive navigation across compact, medium, and expanded size classes.
- `lib/main.dart`: Desktop minimum window size (360 x 600), theme preloading, dynamic `ThemeController` binding, text scale clamp (0.85–1.3).
- `test/navigation_shell_test.dart`: Updated to assert compact (`NavigationBar`), medium (`NavigationRail`), and expanded (`NavigationRail` extended with 'Anchor' title).

---

### 4. Polish Stage 2 Deliverables (Profile Menu & Theme Picker)

#### Files Added & Created
- `lib/widgets/profile/profile_avatar.dart`: 36 dp / 48 dp circular profile avatar with network image caching, loading and error fallbacks, and uppercase initials badge on `palette.accentSoft` background.
- `lib/widgets/profile/profile_menu.dart`: Adaptive profile sheet (bottom sheet on compact < 600 dp; anchored popover width 340 on medium/expanded >= 600 dp). Includes:
  - Header: 48 dp avatar, display name, email.
  - Appearance section: 3-way SegmentedButton (`Light | Dark | System`) with icons, live crossfade lerp, and "Follows your device" caption.
  - Accent color section: 7-accent swatch circles (Iris, Jade, Ember, Saffron, Rose, Lagoon, Plum) with 2.5px ring and contrast-checked checkmark.
  - Live preview strip: 70% progress bar, completed task item, and streak chip.
  - Sign out row with confirmation dialog ("Sign out of Anchor?" with Cancel and Sign out).
  - Version footer: package version via `package_info_plus`.
- `test/profile_menu_test.dart`: 9 tests covering avatar initial fallback, display name extraction, appearance mode toggling, accent swatch selection, sign out confirmation, and 360x640 + 1280x800 responsive overflow checks.

#### Files Modified
- `lib/core/constants/theme.dart`: Default mode set to `ThemeMode.light` (clean, calm wireframe appearance by default; no unintended dark mode switch). Added `_syncToCloud` and `syncFromCloudOnSignIn` for best-effort Supabase user metadata synchronization (`theme_mode`, `theme_accent`).
- `lib/screens/home/home_screen.dart`: Removed "+" button and 3-dot kebab menu from AppBar actions. Added `ProfileAvatar(size: 36, onTap: () => ProfileMenu.show(context))` next to refresh button. Refactored all container and text colors to use `context.palette` tokens.
- `lib/screens/home/widgets/todo_item_row.dart`: Refactored all colors to `palette.card`, `palette.border`, `palette.textPrimary`, `palette.textSecondary`.
- `lib/screens/home/widgets/kill_idle_widget.dart`: Themed unlocked button with `palette.accent` and `palette.onAccent`; themed locked card with `palette.card` and `palette.textSecondary`.
- `lib/screens/home/widgets/kill_idle_dialog.dart`: Refactored background, timer, challenge card, and manage prompt pool sheet to `context.palette`.
- `lib/screens/home/widgets/add_todo_sheet.dart`: Refactored background to `palette.cardRaised`, target date chips to `palette.accent`/`palette.border`, and submit indicator to `palette.onAccent`.
- `lib/screens/home/widgets/academic_radar_slot.dart`: Refactored radar container to `palette.card`, rows to `palette.background`, chips to `palette.cardRaised`, texts to `palette.textPrimary`/`textSecondary`.
- `lib/screens/home/widgets/workout_strip_slot.dart`: Refactored container to `palette.card`, checkboxes to `palette.accent` and `palette.onAccent`, and strike-through text to `palette.textSecondary`.
- `pubspec.yaml`: Added `package_info_plus: ^10.2.2`.

---

### 5. Verification Summary
- `flutter analyze`: **0 issues found** (clean).
- `flutter test`: **All 186 tests passed** across the entire test suite (158 existing + 19 Stage 1 + 9 Stage 2).
- Security: All tables protected by Postgres RLS, Storage path-scoped, `--dart-define` key injection.
- Zero Git Push: No changes pushed to git (per explicit user instruction).

---

### 6. Polish Stage 3: Complete Dark Mode One-Shot Fix

#### Step A: Systematic Root Cause Diagnosis Matrix

| Screen / Component | File & Line | Symptom in Dark Mode | Root Cause | Systemic Fix |
|---|---|---|---|---|
| **Expenses Screen** | `lib/screens/expenses/expenses_screen.dart:51` | Body is stark white | Hardcoded `backgroundColor: AppColors.background` (`#FFFFFF`) on `Scaffold` | Remove explicit `backgroundColor` so it inherits themed `ThemeData.scaffoldBackgroundColor` (`#0E0E10`) |
| **Habits Screen** | `lib/screens/habits/habits_screen.dart:29` | Body is stark white | Hardcoded `backgroundColor: AppColors.background` on `Scaffold` | Remove explicit `backgroundColor` so it inherits themed `scaffoldBackgroundColor` |
| **Workout Screen** | `lib/screens/workout/workout_screen.dart:50` | Body is stark white | Hardcoded `backgroundColor: AppColors.background` on `Scaffold` | Remove explicit `backgroundColor` so it inherits themed `scaffoldBackgroundColor` |
| **Academics Screen** | `lib/screens/academics/academics_screen.dart:89` | Body / sheets white | Hardcoded `backgroundColor: AppColors.background` on `Scaffold` | Remove explicit `backgroundColor` so it inherits themed `scaffoldBackgroundColor` |
| **Academics Chips** | `lib/screens/academics/academics_screen.dart:225` | Unselected subject chips invisible; add subject chip text faint | ActionChip / ChoiceChip styles using `AppColors.primaryText` (`#111111`) and missing dark `ChipThemeData` | Map `ChipThemeData` in `buildTheme` for dark mode with `palette.card` surface, `palette.border`, and `palette.textPrimary`/`textSecondary` labels |
| **Academics Module Cards** | `lib/screens/academics/widgets/syllabus_tab.dart:180` | Module cards remain white with dark text; 3-dot menu faint | Cards use default container or `AppColors.surface` (`#F4F4F5`); `CardThemeData` not fully mapped for dark | Replace with `palette.card`, `palette.border`, and ensure `CardThemeData` maps `surfaceContainer` |
| **Expenses Metric Cards** | `lib/screens/expenses/widgets/expense_metrics_header.dart` | 4 metric cards remain light with low contrast | Hardcoded `AppColors.surface` / `AppColors.background` containers | Use `palette.card`, `palette.border`, `palette.textPrimary`, `palette.textSecondary` |
| **Segmented Controls** | Academics, Expenses, Habits, Workout | Segmented controls have light gray tracks, black selected pills, faint unselected text | Custom button styles or default `SegmentedButtonThemeData` using M3 seed colors | Unify in `buildTheme`: in dark mode, selected = `palette.accent` fill with `palette.onAccent` text; unselected track = `palette.card` with `palette.border` hairline; unselected text = `palette.textSecondary` |
| **Month / Day Selectors** | Expenses & Workout | Light gray track with black selected pill, faint arrows | Explicit `AppColors.surface` containers and hardcoded text/icon colors | Refactor to use `palette.card`, `palette.border`, `palette.textPrimary`, `palette.textSecondary`, with selected day = `palette.accent` / `palette.onAccent` |
| **Habits App Bar Action** | `lib/screens/habits/habits_screen.dart:40` | `+ New Habit` outlined button invisible (dark-on-dark) | `OutlinedButton.styleFrom(foregroundColor: AppColors.primaryText)` | In `OutlinedButtonThemeData`, set dark border to `palette.border` (or `palette.accent`) and foreground to `palette.textPrimary` |
| **Habits Loading Spinner** | `lib/screens/habits/widgets/habits_overview_tab.dart` | Loading indicator is a tiny black dot on white | `CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(AppColors.primaryText))` | Map `ProgressIndicatorThemeData(color: palette.accent, linearTrackColor: palette.border, circularTrackColor: palette.border)` |
| **Workout Split Card** | `lib/screens/workout/workout_screen.dart` | Split card is light gray | Container color set to `AppColors.surface` | Change to `palette.card` and `palette.border` |
| **Workout Empty State & Outlined Button** | `lib/screens/workout/workout_screen.dart:421` | Empty-state title near-white on white; `Add Exercise` button faint | `EmptyState` and `OutlinedButton` inheriting incomplete M3 dark surface roles | Complete M3 `ColorScheme` in `buildTheme` + `palette` tokens |
| **Bottom Sheets & Dialogs** | All modal sheets & dialogs | Surfaces white in dark mode | Hardcoded `backgroundColor: AppColors.background` | Use `palette.cardRaised` (`#1E1E22`), `BottomSheetThemeData`, and `DialogThemeData` |
| **Double Plus Sign Regression** | `add_transaction_sheet.dart:273` | Button text contains redundant `+` (`+ Move to Savings` / `+ Log Transaction`) | Inconsistent button label format | Change label to clean `'Move to Savings'` and `'Log Transaction'` without leading `+` |

---

### 7. Polish Stage 3: Home Complete

#### Implementation Details
- **Layout & Responsiveness**:
  - Compact / Medium (< 900 dp): Single column inside centered `PageContainer` (Header, Kill Idle Time area, Today's Tasks card, Tomorrow section, Academic Radar, Workout strip).
  - Expanded (>= 900 dp): Responsive two-column layout with left column flex 3 (Header, Kill Idle, Today's Tasks, Tomorrow) and right column flex 2 (Academic Radar, Workout strip).
  - Header block: Local time greeting ("Good morning / afternoon / evening") with localized date in secondary text ("Saturday, 14 Nov").
- **Duplicate Add Controls Removed**:
  - Removed top "+" AppBar action button and "Add Task" link button.
  - Home features strictly a single inline input (`home_quick_add_input`) with accent submit button and date chip selector (Today / Tomorrow / Pick date), plus the small `+` in the Tomorrow section (`tomorrow_add_button`).
- **Today's Tasks Card with Clockwise Progress Stroke**:
  - Custom `CardProgressStrokePainter` tracing rounded rectangle clockwise from top-left, animated with `TweenAnimationBuilder` (`Motion.moment`, `Curves.easeOutCubic`) in both directions.
  - Count chip morphs dynamically from `3/5` to `All done` with check icon at 100% via `AnimatedSwitcher`.
  - Achievement moment: Soft `PulseRing` accent pulse and `Haptics.success()` trigger strictly on transition into "all done" (guarded against re-firing on subsequent rebuilds or initial launch).
- **Task Rows**:
  - Custom `AnimatedCheckbox` paired with accessible standard Semantics.
  - Animated strike-through text (200 ms).
  - Rollover count displayed as warning-soft `Tag` with repeat icon.
  - Desktop hover visibility for trailing delete action (`MouseRegion`), persistent on touch devices.
  - Delete with `CollapseOnRemove` animation and 4-second Undo snackbar (`restoreTodo`).
- **Tomorrow Section**:
  - Collapsible `AppCard`-styled section with count chip and expansion chevron.
  - Small `+` button revealing inline input for tomorrow (`tomorrow_quick_add_input`).
- **Kill Idle Time Area & Focus Challenge Dialog**:
  - Locked state renders clean muted status row with lock icon and `AnimatedProgressBar`.
  - Unlocked state renders active accent button with `PulseRing`.
  - Transitions cleanly via `AnimatedSwitcher` without retaining inactive widgets in the tree.
  - Prompt seeding race guard: Single in-flight future lock in `IdlePromptsNotifier` with `002_idle_prompts_unique.sql` unique constraint on `(user_id, prompt_text)`.
  - Redesigned focus dialog/sheet with circular 15:00 countdown timer ring (`_TimerRingPainter`), tabular figures, Start/Pause/Reset controls, completion celebration, shuffle cross-fade, and pool manager with undo.
- **Automated Guard & Test Metrics**:
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all surfaces and sheets dark-mode compliant).
  - `test/home_polish_test.dart`: **7/7 PASSED** (stroke math, prompt seeding guard, count chip morphing, achievement moment, responsive layouts).
  - Total test suite: **203 unit, widget, and guard tests** passing across 20 test files.
  - `flutter analyze`: **0 issues found** (clean).

---

### 8. Polish Stage 4: Academics (+ Home Radar) Complete

#### Implementation Details
- **Database Migration & Models**:
  - `supabase/migrations/003_chapter_studied.sql`: Added `is_studied boolean not null default false` with idempotent `if not exists` check.
  - `lib/models/chapter.dart`: Updated `Chapter` model with `isStudied` field, JSON serialization, `copyWith`, and value equality.
- **Provider Infrastructure (`lib/providers/academics_providers.dart`)**:
  - Added `ChaptersNotifier.toggleStudied(chapterId)`: Optimistic toggle of chapter studied status with rollback on failure.
  - Added `AcademicItemsNotifier.markExamCompleted(id)`: Sets `is_completed = true` in Supabase and cancels active notification reminders.
  - Added `AcademicItemsNotifier.editItem(...)` and `AcademicItemsNotifier.restoreItem(...)`: Handles assignment editing and undo restores with automated notification cancellation/rescheduling.
  - Updated `sortExams` and `filterUrgentExams`: Completed exams are strictly excluded (`!i.isCompleted`) while remaining in the database until automated daily cleanup.
  - Added `chapterFileCountProvider(chapterId)`: Reactive lookup of file attachments per chapter.
  - Added `SubjectSyllabusStats` & `subjectSyllabusStatsProvider(subjectId)`: Computes overall studied percentage and module/chapter counts (safe against division by zero).
  - Added `ModuleSyllabusStats` & `moduleSyllabusStatsProvider(moduleId)`: Computes per-module progress and studied counts.
  - Added `subjectPendingAssignmentsCountProvider(subjectId)`: Reactive count of incomplete assignments for subject chip badges.
  - Added `AssignmentGroup` and `groupAssignments(items, today)`: Partitions coursework into Overdue, Due today, This week, Later, and Completed groups.
- **New Shared Widgets (`lib/widgets/academics/`)**:
  - `urgency_tone.dart`: `UrgencyTone` enum (overdue: danger, soon: warning, normal: accent) with soft background, border, and foreground tokens.
  - `countdown_pill.dart`: `CountdownPill` rendering `Today`, `1d`, `2d`, or `Overdue Xd` with tabular figures and urgency coloring.
  - `deadline_bar.dart`: `DeadlineBar` 4dp thin proximity bar animated with `TweenAnimationBuilder` (1.0 at 0 or overdue, 0.5 at 7 days, 0.0 at 14+ days).
  - `assignment_tile.dart`: `AssignmentTile` featuring `AnimatedCheckbox`, strikethrough text, subject `Tag`, `CountdownPill`, `DeadlineBar`, `EditAssignmentSheet`, desktop hover, and undoable delete (`CollapseOnRemove` + 4-second Undo snackbar).
  - `exam_countdown_tile.dart`: `ExamCountdownTile` with large tabular days remaining counter, exam-day accent border, and "Mark as done" achievement flow (checkmark draw-in, `PulseRing`, `Haptics.success()`, 300ms slide/collapse dismissal).
  - `chapter_row.dart`: `ChapterRow` featuring `AnimatedCheckbox` studied toggle, file count badge (`paperclip` + count), title dimming without strikethrough when studied, and vault sheet opener.
  - `edit_assignment_sheet.dart`: Adaptive bottom sheet for editing assignment title, subject, and due date with notification rescheduling.
- **Academics Screen & Tabs**:
  - `AcademicsScreen`: Centered `PageContainer`, 200ms segment fade-through, horizontal subject chips with pending assignment count badges, and restyled accent text-button add controls.
  - `AssignmentsTab`: Grouped into collapsible sections (**Overdue**, **Due today**, **This week**, **Later**, and collapsed **Completed**), count chips, and 2-column wide layout on expanded (>= 900 dp).
  - `ExamsTab`: Strict `due_date ASC` countdown list, exam-day completion, and 2-column wide layout on expanded (>= 900 dp).
  - `SyllabusTab`: Subject header card with overall studied % progress bar, module `AppCard` expansion sections with progress bars and session expansion memory, module completion bar pulse, two-pane layout on expanded (>= 900 dp).
- **Home Radar Restyle**:
  - Restyled `AcademicRadarSlot` using compact `AssignmentTile` (incomplete, next 7 days) and compact `ExamCountdownTile` (incomplete, next 14 days with exam-day "Mark as done" flow).
  - "Academic Radar" header with count chip and "All clear." empty state.
- **Automated Guard & Test Metrics**:
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all dark surfaces and WCAG contrast verified).
  - `test/academics_polish_test.dart`: **11/11 PASSED** (urgency thresholds, pill labels, deadline fill fractions, assignment grouping, exam completion & filtering, studied math & rollback, responsive layouts at 360x640, 800x1000, 1280x800 with text scale 1.3).
  - Total test suite: **214 unit, widget, and guard tests** passing across 21 test files with 0 failures.
  - `flutter analyze`: **0 issues found** (clean).

---

### 9. Phase 9 Summary: Notifications Overhaul

#### Overview & Scope
Complete overhaul of the Anchor notification system on Android (safely non-operational on Windows, web, and other desktop/unsupported targets). The system introduces:
- A friendly adaptive pre-permission bottom sheet after sign-in once the Home screen is displayed.
- Academic reminders for exams and assignments with configurable timing offsets (Morning of, Evening before, 1 day, 2 days, 3 days, 1 week before) and an overdue assignment nudge.
- Per-habit reminders with custom time picker, weekday selector chips, smart skip when already checked in today, and inbox-style grouping for habits sharing the same reminder time slot.
- Daily expense reminder with custom time picker and smart skip when at least one transaction was logged today.
- Quiet hours shifting logic: shifting reminder times to after the quiet window (handles both same-day windows like 13:00–15:00 and overnight windows like 22:00–07:00).
- Unified Notifications settings page accessible from ProfileMenu (above Sign out) and from dismissible gentle hint banners in Habits and Expenses screens.
- Resilient scheduling across app restarts, device reboots, and timezone changes; clean cancellation of all reminders on sign-out.
- Automated static verification script (`tool/check_notifications_setup.dart`), comprehensive unit tests, and widget tests.

---

#### 1. Platform Setup & Manifest Verification
- **Android Manifest (`android/app/src/main/AndroidManifest.xml`)**:
  - `POST_NOTIFICATIONS` (Android 13+).
  - `RECEIVE_BOOT_COMPLETED` (reschedules alarms on reboot).
  - `VIBRATE` (haptics and notification vibrations).
  - `SCHEDULE_EXACT_ALARM` (Android 12+).
  - **Removed**: `USE_EXACT_ALARM` (forbidden by Google Play policies unless app is an alarm clock/calendar app).
  - **Broadcast Receivers registered**:
    - `com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver`
    - `com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver`
    - `com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver`
- **Proguard Rules (`android/app/proguard-rules.pro`)**:
  - Keep rules for `com.dexterous.flutterlocalnotifications.**` and `com.google.gson.**` to prevent release build minification crashes.
- **Static Verification Script (`tool/check_notifications_setup.dart`)**:
  - Asserts presence of required permissions, receivers, desugaring in `build.gradle.kts`, Proguard keep rules, and notification small icon declarations. Passed cleanly.

---

#### 2. Stable Notification ID Scheme & Collision Guarantee
Deterministic 31-bit non-colliding integer IDs partitioned across clear domains:

| Category | Range | ID Formula |
|---|---|---|
| **Academics** | `100,000,000` – `199,999,999` | `100,000,000 + (hash(itemId) % 1,000,000) * 10 + offset.index` |
| **Habits (Individual)** | `200,000,000` – `289,999,999` | `200,000,000 + (hash(habitId) % 1,000,000) * 10 + weekday` |
| **Habits (Grouped Slot)** | `290,000,000` – `299,999,999` | `290,000,000 + (slotMinuteOfDay * 10) + weekday` |
| **Expenses (Daily)** | `300,000,000` – `300,000,007` | `300,000,000 + weekday` |
| **Test Notification** | `999,999,999` | Static ID `999,999,999` |

---

#### 3. SharedPreferences & Cloud Sync Keys

| Preference Key | Type | Default Value | Description |
|---|---|---|---|
| `notif_settings_json` | String (JSON) | Spec defaults | Complete serialized `NotificationSettings` payload |
| `notif_permission_status` | String | `'notAsked'` | Permission state: `'notAsked'`, `'granted'`, `'denied'`, `'permanentlyDenied'`, `'systemOff'` |
| `notif_pre_prompt_dismissed` | Bool | `false` | True when user dismissed pre-permission sheet |
| `notif_pre_prompt_dismissed_at` | Int | `0` | Epoch timestamp of last dismissal (7-day cooldown) |
| `notif_last_synced_timezone` | String | `''` | Last synced timezone name (triggers resync if changed) |
| `notif_dismissed_hint_habits` | Bool | `false` | Dismissal state of the Habits screen hint banner |
| `notif_dismissed_hint_expenses` | Bool | `false` | Dismissal state of the Expenses screen hint banner |

*Note*: In addition to SharedPreferences, settings are best-effort mirrored to Supabase `user_metadata['notification_settings']` on update and restored on sign-in.

---

#### 4. Notification Channels & Routing (Deep Links)
- **Channels**:
  - `academics`: Name: "Academics", Description: "Reminders for assignments and exams", High importance.
  - `habits`: Name: "Habits", Description: "Daily reminders for your habits", High importance.
  - `expenses`: Name: "Expenses", Description: "Daily reminder to log expenses", High importance.
- **Deep Link Dispatcher (`NotificationRouter`)**:
  - `anchor://academics`: Opens Academics tab.
  - `anchor://habits`: Opens Habits tab.
  - `anchor://expenses`: Opens Expenses tab.
  - `anchor://home`: Opens Home tab.
  - `anchor://quickadd?type=expense`: Opens Expenses tab and immediately presents Quick Add sheet with `Expense` selected.
  - `anchor://quickadd?type=todo`: Opens Home tab and presents Quick Add sheet with `To-do` selected.

---

#### 5. Section 7 Manual Device Verification Checklist (for Physical Testing)

- [ ] **1. Clean Install / First Launch**:
  - Sign in on a clean Android 13+ device/emulator.
  - Confirm the pre-permission sheet appears once the Home screen is displayed.
  - Tap "Maybe later" -> confirm sheet closes and no system dialog appears.
  - Verify the 7-day cooldown: reopen app -> confirm sheet does not reappear.
  - Go to Profile -> Notifications -> tap "Enable notifications" -> confirm system permission dialog appears.
  - Tap "Allow" -> confirm status changes to "Active" with green accent dot.
- [ ] **2. Academic Reminders**:
  - Create an assignment due tomorrow.
  - In Notifications settings, confirm "Evening before" is selected with evening time set to a few minutes ahead.
  - Wait for notification -> verify title, body, and tap opens Academics tab.
  - Create an exam due in 3 days. Verify reminder schedules at configured time.
  - Mark assignment as done -> verify scheduled notification is cancelled (`Dump scheduled notifications` shows it removed).
- [ ] **3. Habit Reminders & Smart Skip**:
  - Create Habit A and Habit B, both set to current weekday at 5 minutes in the future.
  - Verify grouped inbox notification is scheduled.
  - Mark Habit A as done in app before trigger time.
  - Wait for trigger time -> confirm notification only prompts for Habit B.
  - Mark Habit B as done as well -> confirm notification is skipped entirely for today.
- [ ] **4. Expense Reminder & Smart Skip**:
  - Set daily expense reminder for a few minutes ahead.
  - Verify notification is scheduled.
  - Log an expense transaction in the app.
  - Verify the notification for today is immediately cancelled/skipped and next-fire is tomorrow.
- [ ] **5. Quiet Hours**:
  - Set quiet hours from 22:00 to 07:00.
  - Schedule an evening habit reminder at 23:00 -> verify next-fire is shifted to 07:00 next morning.
- [ ] **6. Battery & OEM Optimization**:
  - In Notifications settings, scroll to "Battery & Delivery Guide".
  - Tap brand chips (Samsung, Xiaomi, OnePlus, Pixel, Oppo/Vivo) -> confirm tailored battery optimization instructions display.
- [ ] **7. Sign Out Cleanup**:
  - Tap "Dump scheduled notifications" to verify active alarms exist.
  - Sign out via ProfileMenu.
  - Confirm all active notifications and alarms are completely cancelled (`cancelAll()`).

---

#### 6. Automated Guard & Test Metrics
- `tool/check_notifications_setup.dart`: **PASSED** (all static manifest/build assertions verified).
- `test/notifications_unit_test.dart`: **21/21 PASSED** (ID collision math, quiet hours shift, expense next-fire & smart skip, academic offsets, habit reminders & grouping, JSON serialization roundtrip).
- `test/notifications_widget_test.dart`: **7/7 PASSED** (Pre-permission sheet, Notifications settings screen layout at 360x640 with textScale 1.3, test notification trigger, habit toggles, ProfileMenu row, hint banners).
- `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors across entire codebase).
- `test/guards/dark_surfaces_test.dart`: **PASSED** (Dark surfaces, zero light leaks, WCAG contrast verified).
- `flutter analyze`: **0 issues found** (clean).

---

#### 7. Android Notification Icon & High Importance Hotfix
- **Root Cause of Test Notification Failure**: `NotificationService.smallIcon` was defined as `'@drawable/ic_stat_anchor'`. On Android, `FlutterLocalNotificationsPlugin` resolves resource IDs via `context.getResources().getIdentifier(name, "drawable", packageName)`. Supplying the `'@drawable/'` prefix causes Android's resource lookup to fail (`resourceId == 0`), throwing a `PlatformException(invalid_icon)` on `initialize()` and `show()`. This silently prevented the plugin from initializing channels or displaying any notifications.
- **Fix**: Updated `smallIcon` to `'ic_stat_anchor'` in `lib/core/services/notification_service.dart` and added static assertions in `tool/check_notifications_setup.dart`.
- **Channel Importance & Heads-Up Display**: Upgraded `academicChannelId`, `habitChannelId`, and `expenseChannelId` to `Importance.high` with `Priority.high` so notifications display immediate heads-up banners on screen with sound and vibration rather than resting quietly in the notification drawer.
- **ARM APK Rebuilt**: Fresh release APKs assembled with the hotfix.

---

### Polish Stage 8 Summary: Habits Page Redesign (Rich Cards, Per-Habit Heatmaps, Frequency & Notes)

- **Database Migration (`supabase/migrations/006_habit_frequency_notes.sql`)**:
  - Idempotent migration adding flexible scheduling and contextual reflection:
    - `habits.days_per_week smallint not null default 7 check (days_per_week between 1 and 7)`
    - `habits.scheduled_days smallint[] check (scheduled_days is null or array_length(scheduled_days, 1) between 1 and 7)`
    - `habit_logs.note text check (char_length(note) <= 280)`
  - Safe against multiple executions; preserves existing habit logs and check-in history.

- **Data Models & Pure Utility Math**:
  - `Habit` model (`lib/models/habit.dart`): Added `daysPerWeek`, `scheduledDays`, `isScheduledForWeekday(int)`, `isScheduledOnDate(DateTime)`, `goalSummary` (`"Every day"` vs `"Mon, Wed, Fri"` vs `"3 days / week"`), copyWith, serialization, and equality.
  - `HabitLog` model (`lib/models/habit_log.dart`): Added `note` (max 280 characters), copyWith, serialization, and equality.
  - `StreakUtils` (`lib/core/utils/streak_utils.dart`):
    - `currentStreak`: Updated with `scheduledDays` awareness (skips unscheduled days without breaking consecutive streak; unlogged today holds streak until day end).
    - `bestStreak`: Computes longest consecutive scheduled run all-time.
    - `thisMonthStats`: Computes completed vs target scheduled days elapsed in the active month with rounded percentage.
    - `completionPercentageForDays`: Multi-window consistency calculation (30-day, 90-day).

- **State Management & Providers (`lib/providers/habits_providers.dart`)**:
  - `createHabit` & `editHabit`: Expanded with `daysPerWeek` and `scheduledDays` parameters.
  - `restoreHabit`: Restores deleted habit and optionally its cascade logs for 4-second Undo.
  - `setNote`: Sets log note and checks off habit if uncompleted for today.
  - `habitCardStatsProvider`: Memoized provider computing streak, best streak, this month stats, and all-time check-ins per habit.
  - `HabitHeatmapData` & `computeHabitHeatmapData`: Computes 7 rows x N week columns, Monday-first alignment, weekday letters M/W/F, month headers, and cell states (`future`, `notScheduled`, `todayUndone`, `todayDone`, `missed`, `done`).
  - `habitNotesProvider`: Retrieves recent notes for habit detail sheets.

- **UI Components Created & Updated**:
  - **Habit Heatmap Grid (`lib/screens/habits/widgets/habit_heatmap_grid.dart`)**:
    - `CustomPainter` rendering 7 rows x N week columns with Monday-first alignment.
    - Responsive cell sizing with 2dp corner radius, hairline borders, and Monday/Wednesday/Friday row labels.
    - Today cell pop scale animation (`_popScale`).
    - Cell hit-testing with interactive day inspection modal sheet showing date, completion status, note, and quick-toggle.
  - **Habit Note Sheet (`lib/screens/habits/widgets/habit_note_sheet.dart`)**:
    - Bottom sheet with multiline text field (max 280 chars), character counter, and save action.
    - Saves note to `habit_logs.note` and automatically marks habit done if uncompleted.
  - **Habit Detail Sheet (`lib/screens/habits/widgets/habit_detail_sheet.dart`)**:
    - 12-month horizontal scrollable heatmap (52 weeks) with month headers.
    - Consistency metrics (30-day %, 90-day %, best streak, all-time check-ins).
    - Chronological recent notes list with timestamps and note text.
  - **Add & Edit Habit Sheet (`lib/screens/habits/widgets/add_habit_sheet.dart`)**:
    - Updated with Frequency Repeat chips (`Every day` vs `Choose days` with Mon..Sun toggle chips and validation requiring at least 1 day selected).
    - Reminder shortcut linking directly to notification settings.
  - **Habit Card (`lib/screens/habits/widgets/habit_card.dart`)**:
    - 44dp icon with bounce and tilt animation on today completion.
    - Title with goal summary line (`Mon, Wed, Fri` with bell icon when reminder active).
    - 3 metric tiles: `day streak`, `this month %`, `check-ins`.
    - Embedded per-habit heatmap grid (last 12 weeks on compact, 16 on expanded).
    - Morphing `Done` button (soft fill $\rightarrow$ filled accent with checkmark and tabular check counter), `Add note` button (displays `Note` with filled dot when note exists), and insights button.
    - Overflow menu (`Edit habit`, `Change icon`, `Reminder`, `Delete` with 4s Undo SnackBar and unmounted ref safety).
    - Whole-card tap opens `HabitDetailSheet`.
  - **Habits Screen & Overview Tab (`lib/screens/habits/habits_screen.dart` & `widgets/habits_overview_tab.dart`)**:
    - Top bar: `Habits` title, `+ New Habit` outlined button (the only add control), `Refresh` button, and `ProfileAvatar`.
    - Top segmented toggle: `Overview | Weekly Report`.
    - Compact `Today` strip with tabular `CountUpText`, `AnimatedProgressBar`, and all-done pulse moment.
    - Search and filter row (visible when $\ge 4$ habits; 200ms debounced search; filter options: `All`, `To do today`, `Done today`).
    - `Your habits` section header, cards in creation order.
    - Relocated `Insights` section (`MonthlyHeatmap` + `MonthlyRealityReportCard`) below habit cards with dock clearance.

- **Responsive & Accessibility Matrix**:
  - Single-column layout on compact and medium viewports (<900dp), 2-column card grid on expanded viewports ($\ge 900$dp).
  - Hardened against layout overflows: `PageTopBar` action row with `Flexible(fit: FlexFit.loose, child: FittedBox(child: Row(actions)))`, `NotificationHintBanner` title with `maxLines: 2, overflow: TextOverflow.ellipsis`, and `Today` strip with `FittedBox`.
  - Zero overflow verified across viewports (320x568, 360x640, 412x915, 800x1280, 1280x800) at 1.3x text scale.

- **Automated Guard & Test Metrics**:
  - `test/habits_redesign_test.dart`: **17/17 PASSED** (StreakUtils scheduled days, best streak, thisMonthStats, computeHabitHeatmapData, rich card layout, Done toggle & Today strip, Add note sheet & save, Detail sheet & 12-month consistency, Delete & 4s Undo, search & filter debouncing, frequency validation, responsive viewports at 1.3x text scale).
  - `test/habits_polish_test.dart`: **11/11 PASSED**.
  - `test/habits_widget_test.dart`: **6/6 PASSED**.
  - `test/guards/no_hardcoded_colors_test.dart`: **PASSED** (0 hardcoded colors).
  - `test/guards/dark_surfaces_test.dart`: **PASSED** (all dark surfaces and WCAG contrast verified).
  - `test/quick_add_test.dart`: **25/25 PASSED**.
  - `dart analyze`: **0 issues found** (clean).





