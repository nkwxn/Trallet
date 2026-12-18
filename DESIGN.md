# Trallet | UI/UX Design System

Status: proposed v1 design, grounded in the existing asset catalog on main. This file governs new UI and incremental visual improvements to existing UIKit screens. Do not rewrite existing screens solely to apply the design system.

## 1. Design direction

Warm, understated, practical. Trallet should feel like a native travel ledger, not a banking dashboard or a travel booking app. Prioritize fast entry, clear monetary hierarchy and legible content in bright outdoor conditions and at night. Prefer system navigation, forms, sheets, menus and SF Symbols; no custom tab bar or imitation of system materials.

## 2. Verified color assets

Source: `Trallet/Supporting Files/Assets.xcassets/` on main tree `a3da161f7f0f01b85236d9151465ffba465e4927`. Hex values below reproduce the stored component bytes. Accent is Display P3, not sRGB; preserve the original color space. Card alpha is part of the asset, not an opaque hex.

| Asset / role | Light / any | Dark | Color space |
|---|---|---|---|
| AccentColor / brand accent | #D6724C, 100% | #DD8B60, 100% | Display P3 |
| BackgroundColor / app canvas | #ECEBDB, 100% | #1E2521, 100% | sRGB |
| CardBackground[U+0010]Color / card surface | #FFFFFF, 50% | #5D5D5D, 25% | sRGB |

The card colorset name contains a U+0010 control character between Background and Color. `[U+0010]` is a human-readable marker, not the actual asset name. Audit Swift, storyboard and XIB references; rename to `CardBackgroundColor` in one controlled change, preserve both appearance entries, and validate runtime asset lookup and rendering. Do not type the malformed name into new source. Until renamed, use a centralized compatible surface fallback or the existing view behavior, not a new hardcoded brand value. Do not apply another opacity to the card color. Composite against the app background; use opaque system backgrounds for sheets where appropriate.

## 3. Proposed additional semantic palette

These are new sRGB tokens, not values found in the repository. Add named appearance-aware assets only after contrast validation. Use native `.primary`, `.secondary`, `.separator`, `.systemBackground` and adaptive system colors where suitable. Suggested hex values establish a visual target; rendered contrast takes precedence.

| Token | Light | Dark | Purpose |
|---|---|---|---|
| PrimaryText | #222822 | #F4F5EF | Primary labels and amounts |
| SecondaryText | #535B51 | #B9C1B6 | Supporting text |
| BorderSubtle | #C9CABE | #454E47 | Decorative separators, not sole control boundaries |
| ActionFill | #A9472A | #DD8B60 | Accessible solid action background |
| OnActionFill | #FFFFFF | #1E2521 | Solid action foreground |
| SuccessText | #216644 | #83D5A5 | Funding / positive status |
| ExpenseText | #A13A2C | #FFAA98 | Expense / destructive status |
| WarningText | #80500F | #F0C47D | Budget warnings |

Keep brand orange for non-text emphasis, selection, illustrations and suitable accents. Do not assume white text on AccentColor passes normal text contrast. Use ActionFill/OnActionFill for prominent buttons and validate rendered P3/sRGB combinations, transparency, chart labels, disabled states and high-contrast settings. Expense/income states also use sign, icon and text; avoid relying on red/green only.

### Implementation

Centralize SwiftUI and UIKit colors through DesignSystem: `Color("AccentColor")`, `UIColor(named: "AccentColor")`, `Color("BackgroundColor")`, `UIColor(named: "BackgroundColor")`. Add `AppColors`/`UIColor` accessors with safe semantic fallbacks; no force unwrap. Use `Color("CardBackgroundColor")` only after the rename is verified. No asset duplication per feature. Existing OrangeBorderTextField uses AccentColor; maintain and improve contrast where needed.

## 4. Typography

Use San Francisco via system text styles. Sizes below are approximate default iOS point sizes, not fixed sizes. Use Dynamic Type, SwiftUI `.font(.body)` etc. and UIKit `preferredFont(forTextStyle:)` with `adjustsFontForContentSizeCategory = true`.

| Role | Style | Default pt | Weight |
|---|---|---:|---|
| Navigation large title | largeTitle | 34 | bold |
| Main wallet amount | title | 28 | semibold, monospaced digits |
| Section heading | title3 | 20 | semibold |
| Row title / button | body | 17 | regular / semibold |
| Secondary value | subheadline | 15 | regular |
| Metadata | footnote | 13 | regular |
| Caption | caption | 12 | regular |

Use `.monospacedDigit()` for amounts, not a monospaced font for all text. Keep currency codes visible where ambiguity exists; never truncate essential amounts. Wrap or stack at accessibility sizes rather than shrinking below readable text. Format numbers/dates with Foundation and user locale; add new strings to String Catalog. Do not concatenate translated phrases.

## 5. Layout tokens

- Spacing scale in points: 4, 8, 12, 16, 24, 32, 40. Default horizontal page inset 16, card padding 16, related row spacing 8, section gap 24. Respect native list/form spacing when appropriate.
- Corner radius: 12 for input/compact tiles, 16 for cards, capsule for status pills only. Native buttons retain their platform shape. Prefer subtle borders/surfaces to heavy shadows.
- Touch area: at least 44 x 44 pt, including compact icons. Row height flexible; never clip Dynamic Type text.
- Align content to leading edge, money to trailing edge in comparable rows. Use consistent baseline alignment. Respect safe areas, keyboard, rotation and compact width. No fixed screen-height layouts or custom status bar overlays.
- Support light/dark/system appearance. Apply preference at the hosting window/root so UIKit and SwiftUI agree. Use system navigation backgrounds where practical. Test both orientations supported by target and iPad layout if the existing target includes iPad; no separate tablet redesign.

## 6. Component library conventions

Implement only components needed by the first relevant task. Use native SwiftUI controls with small wrappers or style modifiers, not a custom UI framework. Keep tokens and styling separate from business logic. Naming: `AppColors`, `AppSpacing`, `AppRadius`, `WalletSummaryCard`, `TransactionRow`, `MoneyLabel`, `BudgetProgressCard`, `EmptyStateView`, `InlineErrorView`, `CategoryIcon`, `PrimaryActionButton`. UIKit adapters reuse tokens and system labels, existing cells stay UIKit. Use previews with synthetic states and inject dependencies.

| Component | Contract |
|---|---|
| WalletSummaryCard | Trip name, accounting currency, cash available, spend and optional budget; distinguish archived state |
| MoneyLabel | Locale-aware formatting, currency code where needed, signed amount, accessible spoken value |
| TransactionRow | Category/title, date or time, method, amount, optional receipt icon; entire row opens detail |
| BudgetProgressCard | Spent / budget, remaining or over budget, accessible text alongside progress; clamp bar visual to 0...1 but show actual amounts |
| CategoryIcon | SF Symbol and semantic tint paired with text; fallback for custom categories |
| EmptyStateView | Short title, useful explanation, one clear action |
| InlineErrorView | Specific recoverable error, optional retry; no raw stack trace or private data |
| PrimaryActionButton | One clear action per screen, supports disabled/saving state and 44pt hit area |

Use SF Symbols with labels: `creditcard.fill`, `person.fill` (existing tab icons), `plus`, `fork.knife`, `tram.fill`, `bed.double.fill`, `bag.fill`, `ticket.fill`, `ellipsis.circle`, `chart.bar`, `square.and.arrow.up`, `archivebox`. Verify symbol availability on iOS 18. Do not overload icons with hidden meanings.

## 7. Screen and navigation specifications

Keep existing three tabs: Wallets, Analysis and Profile. Analysis is a SwiftUI placeholder; apply design tokens when its content is defined. Avoid nested navigation stacks within hosted views. Wallet detail owns the trip context; new SwiftUI destinations are pushed or presented from its UINavigationController using UIHostingController. Sheet cancel/done behavior must preserve drafts appropriately.

### Wallets (existing UIKit)

Large title Wallets, Add (+), existing wallet cards/list. Prioritize trip name and cash balance with currency; show spend and budget if available. Provide active/archived selection, sorted recently updated with deterministic fallback. Empty state: "Your next trip starts here" / "Create a wallet to track travel spending." Primary action Create wallet. Keep an edit/delete confirmation flow.

### Wallet detail (existing UIKit)

Header shows trip identity, cash available and total trip spend; card spend is separately labeled. Optional budget progress and button to Budget/Insights. Prominent Add transaction; history grouped newest date first. Filter and export available via toolbar/menu. Distinguish top-ups from expenses and unknown legacy dates. Avoid summing multiple wallets or unrelated currencies. If archived, show read-only status and Restore action instead of Add.

### New/edit transaction (existing UIKit)

Order: expense/top-up, amount in wallet currency, category, payment method (expense), date/time, optional notes, receipt, location. Preserve current data on editing. Use decimal keyboard and clear inline validation; prevent duplicate submissions. Hide card method for top-ups. Save only after successful persistence; cancel confirms if unsaved changes would be lost. No mandatory location or media. For missing rate, show no home equivalent, not zero.

### Budget (new SwiftUI)

Form for optional positive budget amount in wallet currency, clear action to remove budget, preview of spent/remaining. Show over-budget amount as text. Persist through the shared repository. Archive prevents changes until restored.

### Insights (new SwiftUI)

1. Primary KPI: Total spent in accounting currency.
2. Category breakdown: horizontal bars with amounts, percentages and accessible table/list; funding excluded.
3. Spending trend: daily bars via Swift Charts, sorted date, zero-data empty state, consistent axis units. Legacy unknown dates are included in total and disclosed as not charted.
4. Cash vs card: labeled values and shares. No 3D/pie-only chart or misleading axes. Optional comparable home equivalent with coverage label. Drill-down only if required for filtering; no unrelated dashboard.

### Profile (new SwiftUI)

Use an inset-grouped Form/List. Sections: local profile name, default home currency, appearance; data and privacy (reset all data with confirmation); About (version/build, local data explanation). No account, password or sign-out. Default currency applies to new wallets only. Reset confirmation describes scope and irreversibility; provide Cancel and destructive action.

### Export and failure states

Use a native share sheet for one wallet CSV; show progress if generation takes time and explain contents before sharing. Exclude receipt images and coordinates. Empty transaction history may export a header and funding entries if present. Error messages describe action and next step, e.g. "Couldn't save your expense. Your changes are still here. Try again." Show recovery screen if the store fails to load. Permission denied offers manual entry or appropriate Settings guidance; offline indicator only where relevant.

## 8. Accessibility and UX verification

- VoiceOver: logical traversal, readable amounts and currency, meaningful control names, chart summaries, grouped cards without duplicated announcements. Use headings and accessibility values for progress.
- Dynamic Type: default through accessibility sizes; allow multiline labels and vertical layouts. Avoid truncating transaction totals.
- Contrast: target WCAG AA as a design benchmark, 4.5:1 normal text, 3:1 large text and meaningful non-text control boundaries; test actual rendered colors. Support Increase Contrast and Reduce Motion.
- Test on small and large iPhone simulators, light/dark, locale variations (en_US, id_ID, ja_JP), no permissions, airplane mode, and physical device before release. Use actual localized currency examples (JPY 0, USD/IDR 2, KWD 3 decimals; Indonesian retail display conventions do not change accounting precision).
- Review previews and actual screenshots for empty, normal, long content, error and archived states. Do not claim accessibility compliance solely from previews.

## 9. App icon and brand identity

Approved concept (T2.6, 2026-12-08): **"Pinpoint Wallet"** — a travel wallet whose flap clasp is a location pin. The wallet silhouette carries the financial meaning; the pin fused into the clasp carries travel. Two symbols, one composition. No text, letters, gradients, shadows, baked masks or system-generated effects.

### Symbol geometry

Single master geometry shared by every appearance (pixels on a 1024x1024 canvas; source of truth is `MASTER_GEOMETRY` in `Scripts/generate_app_icon.py`):

- Wallet body: rounded rectangle centred at (512, 515), 620 x 470 px, corner radius 92.
- Flap band: top portion of the wallet with a straight seam at y = 470, sharing the wallet outline and top corner radius.
- Pin clasp: head circle radius 122 centred on the seam at (512, 470); tapered tail from a 192 px base tucked under the head to a point at (512, 690).
- The pin never touches the canvas background; it is always wallet-on-background and pin-on-wallet. The operating system applies the icon mask; never bake rounded corners.

### Appearance palettes

Icon-only colors; the app-wide assets in §2 are unchanged. Masters are 8-bit PNGs with an explicit sRGB chunk. The terracotta values are sRGB encodings of the Display P3 accent (P3 `#D6724C` → sRGB `#E46A41`; P3 `#DD8B60` → sRGB `#EA8F55`) so the icon matches the in-app accent on wide-gamut displays.

| Element | Light / Any (RGB, opaque) | Dark (RGBA, transparent canvas) | Tinted (RGB, opaque grayscale) |
|---|---|---|---|
| Background | `#ECEBDB` (BackgroundColor) | transparent — system dark background shows | `#1C1C1C` |
| Wallet body | `#E46A41` | `#EA8F55` | `#EEEEEE` |
| Flap band | `#B44E2A` | `#A95433` | `#B2B2B2` |
| Pin | `#FFFFFF` | `#1E2521` (BackgroundColor dark) | `#2A2A2A` |

- Light: fully opaque, RGB color type (no alpha channel) — App Store compliant. White pin and deep flap band stay legible when the system frosts or desaturates artwork for the Clear icon style.
- Dark: transparent canvas on Apple's guidance so the system-provided dark background shows through; the pin is a solid brand-dark fill, so the variant is not a simple colour inversion.
- Tinted: grayscale with a dark background and a bright glyph, matching the platform convention — iOS maps luminance onto the user's tint colour, so a light-background grayscale renders as a washed-out pale square while system icons use dark tinted backgrounds with light glyphs. The pin stays dark inside the bright wallet. No per-tint artwork exists; the system manages the user's tint.
- Fallback: if a future system expects a glyph-on-transparent tinted source, regenerate with `--tinted-transparent` (one command, same geometry).

### Master artwork and generation

- Master design and generator: `Scripts/generate_app_icon.py` (Python standard library only; not a member of any Xcode target).
- Regenerate: `python3 Scripts/generate_app_icon.py` writes the three masters and `Contents.json`; add `--sheet <file>` for a comparison sheet (masters, rounded-mask previews, small sizes, five tint simulations), `--svg <file>` for an editable vector export of the light master, `--clean` to remove obsolete legacy icon PNGs not referenced by `Contents.json`, and `--validate` for static asset checks (dimensions, decode, color type, transparency rules, grayscale, palette probes, catalog metadata).
- Never hand-edit the master PNGs; change `MASTER_GEOMETRY` / `MASTER_PALETTE` and regenerate so all appearances stay derived from one geometry.
- Any colour, geometry or filename change must be followed by `--validate` and a simulator build; `actool` warnings are release blockers.

### Asset catalog structure

`Trallet/Supporting Files/Assets.xcassets/AppIcon.appiconset/`: `Contents.json` (Xcode single-size schema, `universal`/`ios`, 1024x1024) plus `AppIcon-Light.png`, `AppIcon-Dark.png`, `AppIcon-Tinted.png`. `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` is unchanged in Debug and Release, and Xcode derives every device icon size (iPhone and iPad) from the single masters. Legacy multi-size files and the dead watchOS entries were removed in T2.6.

### Platform compatibility

- Conventional asset catalog works from iOS 18.0 (the unchanged deployment target) upward; dark and tinted variants are iOS 18+ features, so older systems simply use the light master.
- iOS 26 Home Screen icon styles are system-managed: Default uses the light master, Dark uses the dark master on the system background, and Clear/Tinted derive from the provided artwork and the user's tint. Do not implement alternate icon switching or per-tint assets.
- Icon Composer `.icon` layering was evaluated and rejected for now: it is not installed locally, adds tool/build maintenance, and its differentiated benefits target iOS 26+ clear/Liquid Glass designs, which are out of scope. Revisit only if such an appearance becomes a requirement.

### Launch screen

Launch experience is two coordinated layers (T2.6). It stays static: no spinners, no motion beyond a short crossfade.

1. **System launch screen** — `Info.plist` uses the `UILaunchScreen` dictionary with `UIColorName = BackgroundColor` only. The OS paints the brand background instantly in light and dark. Do not add `UIImageName` artwork: on current runtimes the launch image is scaled/cropped unpredictably (observed distortion at 3.85x), and legacy `UILaunchStoryboardName` screens are not presented at all. The original `Launch Screen.storyboard` was removed in T2.6 for this reason.
2. **In-app brand moment** — `SplashViewController` (UIKit, programmatic) replaces the window root at scene connect and shows the master symbol (`SplashScreenIcon.imageset`) above the "trallet" wordmark (system font, semibold 34, `AccentColor`), vertically centred with a slight upward optical offset. After 0.9 s it crossfades (0.3 s, skipped under Reduce Motion) to the existing `TabContainerView`. It is the same geometry and palette as the app icon, so icon → splash → app reads as one identity.

- `SplashScreenIcon.imageset` contains `SplashLogo.png` (light) and `SplashLogo-Dark.png` (dark): 677 x 527 transparent RGBA tightly cropped around the wallet + pin, generated by `Scripts/generate_app_icon.py` from the same master geometry. Never hand-edit these PNGs; run the generator and keep the two filenames stable.
- Keep the splash free of data loading: it must not wait on Core Data, network or permissions, and the app's real UI must be fully functional when it appears.

### Future maintenance

Keep the three filenames and the single-size schema; keep the sequence "edit master → regenerate → validate → build → check Home Screen appearances on a device". Appearance changes must be verified with the system's Home Screen customization controls (Default, Dark, Clear, Tinted), not by toggling the app's own UI theme.

## 10. Phase 2 implemented design system (2026-12-14)

This section records what the source actually implements. Sections 1–8 remain the target contract; where they differ, the implementation notes here are the current truth.

### Color assets

- The malformed card asset is now `CardBackgroundColor.colorset` (was `CardBackground<U+0010>Color`). Its light variant is `#FFFFFF` at 50% alpha and dark is `#5D5D5D` at 25% alpha, both sRGB. It already carries alpha; never apply a second opacity.
- Added adaptive semantic colorsets: `PrimaryText` (#222822/#F4F5EF), `SecondaryText` (#535B51/#B9C1B6), `BorderSubtle` (#C9CABE/#454E47), `ActionFill` (#A9472A/#DD8B60), `OnActionFill` (#FFFFFF/#1E2521), `SuccessText` (#216644/#83D5A5), `ExpenseText` (#A13A2C/#FFAA98), `WarningText` (#80500F/#F0C47D). Brand `AccentColor` and `BackgroundColor` are unchanged.
- `AppColors` is the single accessor: SwiftUI `Color` constants and UIKit `UIColor` properties with semantic fallbacks (no force unwrap). Prominent buttons use `ActionFill` + `OnActionFill`, not white-on-accent by assumption.

### Tokens and typography

- `AppSpacing` (4/8/12/16/24/32/40; page inset 16, card padding 16, related row 8, section gap 24), `AppRadius` (input 12, card 16), `AppMetrics.minimumTouchTarget` 44.
- `AppTypography` exposes SwiftUI semantic fonts (large title, money/amount with `monospacedDigit`, title3, body, subheadline, footnote, caption) and UIKit helpers built on `preferredFont`/`UIFontMetrics`. `adjustsFontForContentSizeCategory` is enabled on adapted labels. Monospaced digits are used for amounts only, not the whole app.

### Shared components

`MoneyLabel`, `WalletSummaryCard`, `TransactionRow`, `CategoryIcon`, `EmptyStateView`, `InlineErrorView`, and `PrimaryActionButton` live in `Trallet/DesignSystem/DesignComponents.swift`. They format authoritative `Money`/snapshots and never calculate money. UIKit uses `AppMoneyAdapter` for the same locale-aware formatting and accessibility strings. Existing UIKit cells are adapted incrementally rather than replaced.

### Wallet lifecycle presentation

- Wallets list: a native Active/Archived segmented control above the table; default Active. Swipe actions expose Archive/Restore next to Delete; the list switches to the destination tab after the move. Archived rows show the name with an "(Archived)" suffix and a muted name color. Ordering is deterministic: updated/created timestamp descending, then name, then UUID.
- Wallet detail: Archive/Restore toolbar action; archived wallets show an "(Archived)" title, disable Add/Edit, and hide swipe-to-delete. Archived mutations are rejected by the repository, not only by disabled controls.
- Deletion is destructive and confirmed with explicit cascade wording; archive is presented as the reversible alternative, and the confirmation resolves wallets by persistent identity.

### Transaction history, search and filters

- History is newest-first per calendar day, with stable tie-breakers (updatedAt, createdAt, UUID). Legacy rows without a date appear in a trailing "Unknown date" section; with an active date bound they are excluded.
- In-wallet `UISearchController` searches category/custom category and notes, trimmed, case/diacritic-insensitive, partial. Clearing restores the applied filters. The filter control is the search bar bookmark button beside the field; a Sort menu (newest first default, oldest first) sits next to the "Transaction History" title. The sheet uses the brand `BackgroundColor` page surface with `CardBackgroundColor` rows and `ActionFill` tint instead of system grouped colors.
- The filter sheet is SwiftUI presented from the UIKit navigation owner via `UIHostingController`. It offers type (expenses/top-ups/opening balance), category, payment method (cash/card; cash includes funding) and inclusive calendar-day date range. It edits a local draft; Reset keeps the search text, Apply commits, Cancel preserves the previous query. Empty results show an explicit no-matches row.
- `TransactionQuery`/`TransactionQueryMatcher` keep search/filter logic out of both UI frameworks and use Calendar day boundaries. The authoritative wallet summary is never recomputed from filtered rows.

### Transaction entry

- Add Transaction is a floating 56pt bottom-trailing button (`FloatingAddButton`), not a navigation item. iOS 26+ uses native `UIVisualEffectView` + `UIGlassEffect` tinted with the brand accent with an `OnActionFill` glyph; iOS 18–25 falls back to the accessible `ActionFill` fill. It is hidden for archived wallets.
- The final transaction date group has a footer that matches the floating Add Transaction button’s 56-point height. Earlier groups use their standard 18-point footer. Archived wallets and empty search results hide the footers.
- Amount input uses a decimal keypad and `Money.parse` at the wallet currency scale; excessive precision and invalid values are shown inline instead of rounded. The legacy form remains UIKit.
- Top-ups are cash funding; card is hidden/cleared. Changing type resets incompatible values. Save uses a stable per-draft operation ID so repeated taps and retries do not duplicate. A modified draft asks before discarding on cancel. Failures keep the draft and committed data and show a retryable message.

### Accessibility and appearance findings

- Implemented: Dynamic Type–scaling fonts, 44pt target for primary actions, VoiceOver labels distinguishing funding/expense/archived state, and semantic colors for light/dark. `DesignSystemTests` verifies token resolution and formatting.
- Phase 5 hardening: the transaction filter is a 44×44 pt accessible control (native search-field bookmark icon retained visually; overlay exposes identifier `filter` and label "Filter transactions", system control hidden from accessibility). Automated `performAccessibilityAudit` hit-region/description checks pass on Profile and wallet detail. Filter sheet Apply persists displayed date-range defaults when untouched. Footer contract is 18 pt for earlier transaction groups, `FloatingAddButton.diameter` (56 pt) for the final visible group, and hidden for archived wallets and empty search results.
- Localization/accessibility strings: SwiftUI feature strings are in the bundled English `Localizable.xcstrings` baseline; UIKit/Storyboard/XIB extraction remains pending for Indonesian localization.
- Not verified this session in a rendered accessibility pass: increased-contrast appearance, full VoiceOver traversal, compact-width/iPad/landscape screenshots, and measured contrast ratios. These remain manual checks (see `PHASE2_REPORT.md` and `Reports/PHASE5_REPORT.md`).

## 11. Phase 3 implemented design (2026-12-16)

Describes what is implemented in the app. Brand colors, tokens, typography and the app icon sections above are unchanged.

### Profile (SwiftUI, Profile tab)

- Inset-grouped `Form` on the brand `BackgroundColor`, `CardBackgroundColor` rows, `ActionFill` tint, large navigation title "Profile" on the native navigation bar (Liquid Glass on iOS 26+; the brand color comes from the content surface, matching the UIKit screens). The tab owns one `NavigationStack`.
- Sections: **Profile** (avatar circle: initials from up to two words of the display name, or `person.fill`; greeting "Welcome back, {name}" / "Welcome to Trallet"; "Your profile stays on this device."; inline Display Name text field that commits trimmed values as typed, empty clears), **Preferences** ("Default Home Currency" → currency selection; "Appearance" → appearance selection), **Data and Privacy** ("How Your Data Is Stored" → privacy; destructive "Reset All Data" with a progress row while running and a confirmation alert), **About** ("About Trallet" with the bundle version).
- Long names, Unicode and Dynamic Type reflow within the form; touch rows are at least 44 pt.

### Currency selection

- Searchable inset-grouped list over `CurrencyCatalog.supportedCodes` with a "Not set" row; each row shows the ISO code (semibold) above the currency name and a checkmark for the selection. Search matches code and name (case/diacritic-insensitive). Selecting commits immediately and returns; footer explains the default applies to new wallets/currency forms only.

### Appearance selection

- Checkmark list of System / Light / Dark with a one-line description per option and a footer noting the Home Screen icon and system launch screen follow the device. Selecting commits immediately; the whole app updates in place and the selection persists.

### About and privacy

- About: `SplashScreenIcon` artwork, "Trallet", description, "Version {CFBundleShortVersionString} ({CFBundleVersion})" plus explicit Version/Build rows; all values read from the bundle.
- Privacy: six read-only cards (stored on device, no account, optional permissions, works offline with Apple Maps for place search, exports/sharing copies, device backups) written from the actual implementation; no encryption or never-networked claims.

### Reset confirmation and outcome alerts

- Destructive confirmation alert: title "Reset all Trallet data?", message "This permanently removes your wallets, transactions, budgets, receipts, saved locations, and local preferences from Trallet. Files previously exported or stored in device backups are unaffected.", actions Cancel and destructive Reset All Data. Tapping the settings row never resets.
- Outcome alerts: failure ("Couldn't reset Trallet data" with the specific reason, data preserved) and partial cleanup ("Data removed, cleanup unfinished" with the leftover count and instruction to run Reset All Data again). On success the app returns to the empty Wallets screen with default preferences.

### Budget editor (SwiftUI sheet)

- Presented from the wallet detail as a sheet with its own navigation stack: wallet name/currency/total trip spending/current budget summary, "Budget Amount" field with the currency code beside a decimal-pad input, inline validation text, live preview card (same `BudgetProgressCard` as the wallet detail), primary "Save Budget"/"Save Changes" action (disabled while saving or unchanged), and destructive "Remove Budget" (alert-confirmed) when a budget exists.
- Archived wallets show the read-only summary and an "archived" explanatory row instead of the editor; Cancel (toolbar) confirms discarding unsaved edits; interactive dismissal is disabled while edits are unsaved or a save is running; save failures keep the draft and show an inline error with Save available again.

### Budget progress card

- Read-only card: title "Trip Budget" (plus "Read-only" when archived), Budget and Spent rows formatted as `CODE amount`, a linear bar driven by the clamped visual fraction, and a text status line — "8.75% used · USD 365.00 left", "Budget reached · 100% used", "175% used · USD 15.00 over budget" — with `ActionFill` / `WarningText` / `ExpenseText` semantics and explicit wording so color is never the only signal. Bar animation is skipped with Reduce Motion. The card is one VoiceOver element: "Trip budget, 400.00 USD. Spent 35.00 USD. 9% used. 365.00 USD remaining." (over budget: "… 15.00 USD over budget."; archived appends "Read-only.").
- `SetBudgetCard` is the compact no-budget prompt ("Set a trip budget" with chevron; archived: "No trip budget / Restore this wallet to set a budget.").

### Wallet detail and wallet list integration

- Wallet detail hierarchy: wallet status card(s) (cash, optional card) → **Trip Budget row** (hosted via `UIHostingConfiguration`, brand-card inset aligned with the status card) → Transaction History title/sort → history. The floating Add Transaction button, search, filter, sort, swipe actions and existing identifiers are unchanged.
- Wallet list cards are unchanged: the legacy `WalletCell` prototype is a fixed 116 pt layout with a static "Current Balance:" caption and no accessible spare room; adding budget text there would hurt readability at accessibility sizes. Budget status lives on the wallet detail screen, one tap away; the decision is recorded in PHASE3_REPORT as a maintainer-overridable choice.

### Accessibility and appearance behavior (Phase 3 screens)

- Verified on simulator: Light system appearance and Dark forced/system, standard text and accessibility-extra-extra-extra-large (form cards wrap text, budget rows wrap amounts, scrolling reaches every control). Screenshots in `Reports/screenshots/phase3/`.
- Not run: VoiceOver device traversal, increased-contrast rendering, iPad/landscape layouts, physical device.

## 12. Phase 4 implemented design (2026-12-17)

Describes the Insights and CSV export experience actually implemented. Existing brand colors, tokens, typography, app icon and Phase 1–3 surfaces are unchanged; the Analysis tab remains untouched.

### Entry point and navigation

- Wallet detail trailing actions remain Edit and Archive/Restore, with one additional `ellipsis.circle` **Wallet options** button between them. Its menu is labeled “Wallet options” and contains **Insights** (`chart.bar`) and **Export CSV** (`square.and.arrow.up`). Both are available for active and archived wallets; Export is disabled only while an export or share is in progress.
- Insights pushes a hosted SwiftUI `InsightsView` onto the existing wallet `UINavigationController` (no nested navigation stack). The UIKit back button returns to the same wallet detail. The screen uses the native navigation bar with a large “Insights” title at standard sizes and no custom navigation-bar background; at accessibility text sizes UIKit collapses the title to inline. The hosting wrapper restores the wallet flow’s previous large-title preference on pop.

### Insights layout

- Page: `AppColors.background`, 16 pt horizontal inset, 24 pt section gap, vertical ScrollView. Each section is a `AppColors.cardBackground` card with 16 pt padding and 16 pt corner radius. All copy uses `AppTypography`; amounts use `MoneyLabel`/`AppTypography.amount` with monospaced digits; minimum touch target remains 44 pt. No gradients, decorative motion or chart-only information.
- **Overview:** wallet name (wraps), optional Archive capsule, “Accounting currency: CODE”, label “Total trip expenses”, primary exact `MoneyLabel`, expense count (“1 expense”/“N expenses”), and footnote “Excludes opening balances and top-ups.”
- **Spending by category:** section heading; rows sorted by descending amount then label. Each row has `CategoryIcon`, exact stored category (wraps, empty displays “Uncategorized”), percentage, exact amount and an 8 pt brand-accent share bar. At accessibility sizes the name and amount stack vertically so amounts do not truncate. The row is one VoiceOver element, e.g. “Food, 75.00 USD, 60%”.
- **Spending over time:** heading, textual summary of dated expenses and date range, then native Swift Charts daily bars (`BarMark`, brand accent, 220 pt plot). Dates are chronological; explicit date-axis marks show the first/last spending days and limit multi-day trips to roughly five localized `MMM d` labels. The y-axis labels include the currency code and use the currency’s scale (e.g. “USD 75”, “JPY 1,000”, “KWD 1.250”). Each bar exposes its localized date and exact `Money` accessibility value; the chart has a text summary so the financial information is available without interpreting graphics. Undated expenses render a separate disclosure tile: exact amount and count with “Included in total expenses, but not shown in the chart.” If all expenses are undated, the disclosure appears without an empty chart.
- **Payment methods:** Cash and Card rows with icon, label, exact amount, percentage and share bar. Cash uses `AppColors.accent`; Card uses `AppColors.primaryText`; explicit text labels and percentages prevent color-only meaning.
- **Home currency equivalent:** financial values appear only when supported by stored per-expense rate snapshots. Complete coverage shows “Home currency equivalent”, home currency code, exact converted total, and “N of N expenses converted using stored exchange rates.” Partial coverage is titled **“Converted subtotal”** and says “X of Y expenses converted using stored exchange rates. This is not the full trip total.” Mixed home currencies, invalid stored rates, or overflow show a non-numeric unavailable note and never a combined number. With no stored expense rates, the section is omitted unless the wallet has home-currency metadata, in which case a non-numeric note explains why it is unavailable. The complete/partial card is combined for VoiceOver.

### Insights states and feedback

- Loading state uses a small centered ProgressView with “Loading insights…”. The synchronous repository read normally transitions directly to content.
- Zero expenses or a funding-only wallet shows the overview with a `USD 0.00` total and an `EmptyStateView` (“No expenses yet”); the funding-only message explicitly notes that funding is recorded but there are no expenses yet. Category, chart, payment and home cards are omitted.
- Repository/missing-wallet failures show a heading and `InlineErrorView` with Retry; previous loaded data is discarded so stale financial values cannot remain visible.
- Insights reloads from committed repository data on appearance and when the app becomes active. Reopening after a create/edit/delete shows current data without a manual refresh.

### CSV export interaction

- Wallet options → **Export CSV** opens a native alert titled “Export CSV?” explaining that every transaction in the selected wallet is included (opening balance and top-ups included; dates, types, categories, payment methods, amounts, notes and stored rate details) and that receipt images, locations, coordinates and other wallets are excluded. Actions are Cancel and Export CSV.
- On confirmation, duplicate requests are blocked and a non-dismissable sheet shows a native progress indicator with “Preparing CSV…”, the wallet name and a local-only reassurance. When ready, the progress sheet dismisses and the native iOS share sheet (`UIActivityViewController`) presents the CSV file; iPad anchors the popover to the options button. The sheet uses the filename `Trallet-<wallet-name>-<timestamp>-<suffix>.csv`.
- Cancelling or completing sharing removes the app’s staged temp file and re-enables Export; the shared copy at the chosen destination is untouched. Generation failures dismiss progress and show a recoverable alert; wallet data is never changed.
- Archived wallets can export. Export works offline. The privacy screen copy now explains the CSV contents/exclusions and that exported/shared copies survive Reset All Data; reset clears only Trallet’s internal export staging.

### Accessibility and appearance checks (Phase 4 screens)

- Simulated light and dark appearances render the card hierarchy, chart, category/payment bars and share/progress sheets with sufficient token contrast and explicit labels. Screenshots: `Reports/screenshots/phase4/` (overview, chart/payment methods, funding-only, archived/long category, unknown dates, partial home coverage, dark overview/chart, AX XXXL, export confirmation/share sheet).
- Dynamic Type: category rows stack at accessibility sizes; headings and amounts wrap without truncation. A focused Insights journey was verified at accessibility-extra-extra-extra-large; the full multi-wallet UI suite was not run at that size. VoiceOver labels are implemented and checked via accessibility element labels in UI tests, not a device voice pass. Increased contrast, iPad/landscape and physical-device checks remain Phase 5/manual.


## 13. Phase 5 accessibility/design hardening details (2026-12-17, S020)

- Legacy UIKit labels, text fields and buttons in storyboards/XIBs use Dynamic Type text styles (`UICTFontTextStyle*`) with `adjustsFontForContentSizeCategory`; the fixed 97 pt wallet thumbnail glyph and emoji picker glyphs stay non-scaling by design. `WalletCell` applies `AppTypography` to name/balance in `awakeFromNib`.
- Contrast: payment-method detail text uses `AppColors.primaryTextUIColor`; destructive Reset All Data uses `AppColors.expenseText`; disabled `PrimaryActionButton` uses `primaryText` on `borderSubtle` via `PrimaryActionButtonStyle`; Form section headers/footers and helper text use `FormSectionHeader`/`AppColors.secondaryText` (measured ~5.8:1 on `BackgroundColor` light).
- Filter/Budget toolbar Cancel/Apply use plain `.font(.body)` labels with `.fixedSize(horizontal: true)` so glass toolbar styling does not lower contrast or truncate on iPad. Filter sheet dismissal is handled by the presenting `WalletDetailController` (`self.dismiss`). On iPad the search field collapses into a Search button; the filter sits beside it once opened.
- Profile list adds a bottom safe-area inset so the final rows can scroll above the floating tab bar.
- Known limitation (M5-7): at the largest accessibility text size `WalletStatusCell` summary labels can truncate horizontally.

### Adaptive layout checks for T5.6

- Fit content to the current container. Reflow summary cells and charts before amounts or labels clip. Keep scroll position anchored to the same record when space changes. Let the receipt grid adapt to usable width.
- Prefer system bars, sheets and menus. Test vertical bars and overflow. Respect safe areas, keyboard insets, camera and fold regions. Keep Add, Search, Filter, Save and Cancel accessible and clear of the final row. Keep interactive targets at least 44 × 44 pt.
- Preserve editing focus and logical reading order as controls move. Verify English and Indonesian in both appearances at default and maximum accessibility text. Retest `WalletStatusCell` for M5-7.
- Use synthetic wallet content for screenshots. Keep realistic amounts and labels visible. The capture matrix lives in `Reports/PHASE5_MANUAL_CHECKLIST.md`.
