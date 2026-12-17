# Trallet | Phase 3 Completion Report

Date: 2026-12-16
Scope: Phase 3 — SwiftUI Profile, settings and budget management (T3.1–T3.4)
Environment: Xcode 27.3 (27C47), macOS 27.3, iPhone 18 Pro simulator (iOS 27.2, UDID `55B0ACB5-7790-4CEC-B155-FF19D15E4B09`), iOS 18.0 deployment target, Swift 5 language mode.
Git: started clean on `main` at `4f4c415` (Phase 2). All Phase 3 changes are uncommitted in the working tree (no commit/push authorized).

## 1. Executive summary

Phase 3 is implemented and verified at the automated level:

- Profile is now a native SwiftUI settings destination (local display name, default home currency, System/Light/Dark appearance, data & privacy, About) with one injected `SettingsService` over `UserDefaults`. The legacy `homeCurrency` value is reused in place; changing the default only affects future wallet forms.
- Appearance is applied through one authoritative mechanism, `UIWindow.overrideUserInterfaceStyle`, so UIKit screens and hosted SwiftUI update together and immediately, and System mode follows iOS.
- About reads version/build from the bundle; privacy copy matches actual local/offline/permission behavior; the camera permission typo and location copy were corrected.
- Reset All Data requires an explicit destructive confirmation, deletes the financial graph in one Core Data save (with rollback), then cleans app-owned preferences and the pre-migration backup, reports partial failures honestly, is idempotent and retryable, and returns the app to an empty usable Wallets state.
- Per-wallet budgets are set, edited and removed in a SwiftUI editor hosted from the UIKit wallet detail, reusing `Money`, `LedgerCalculator`, `WalletSnapshot` and `setBudget` (now rejecting non-positive budgets). The wallet detail shows a read-only `BudgetProgressCard` derived from the authoritative ledger, synchronized with the existing T1.5b reload paths and independent of filters.

Verification: 206 unit/integration tests and 32 UI tests pass (238 total, 0 failures); Debug and Release simulator builds succeed; simulator light/dark and largest accessibility text size checks were run for the new screens. No Core Data model change, no new dependency, no storyboard/XIB/asset changes.

## 2. Task completion matrix

| Task | Status | Primary evidence |
|---|---|---|
| T3.1 Profile and settings | Complete | `ProfileSettingsTests` (13), `AppearancePreferenceTests` (3), `Phase3UITests` profile/currency/appearance journeys |
| T3.2 About, privacy and reset | Complete | `DataResetTests` (16), `Phase3UITests` reset cancel/confirm/relaunch journey, `AboutView`/`PrivacyView` |
| T3.3 Budget editor | Complete | `BudgetEditorTests` (19), repository zero/negative guard test, `Phase3UITests` create/edit/remove/archive journeys |
| T3.4 Budget summary integration | Complete | `BudgetProgressTests` (9), recalculation/filter-independence tests, `Phase3UITests` within-limit/over-budget/archived journeys |

Details and file lists are in TASKS.md. No task is left partially checked.

## 3. Profile implementation

Files: `Trallet/Features/Profile/{ProfileView,ProfileViewModel,CurrencySelectionView,AppearanceSettingsView,AboutView,PrivacyView}.swift`, `Domain/Models/ProfileSettings.swift`, `Services/Settings/SettingsService.swift`.

- **Profile section**: avatar (initials from up to two words, or `person.fill`), greeting ("Welcome back, {name}" / "Welcome to Trallet"), inline display-name field that trims and commits as typed (spaces inside names preserved; empty clears). No avatar upload, account, email or other personal data.
- **Preferences**: "Default Home Currency" pushes a searchable checkmark list over `CurrencyCatalog` with a "Not set" row; "Appearance" pushes System/Light/Dark with descriptions. Both commit immediately.
- **Data and Privacy**: "How Your Data Is Stored" opens the privacy screen; "Reset All Data" (destructive) opens the confirmation.
- **About**: "About Trallet" row with bundle version; the screen shows `SplashScreenIcon`, name, description and Version/Build from `CFBundleShortVersionString`/`CFBundleVersion`.
- Native `Form`/`List`, brand tokens, Dynamic Type, 44 pt rows, AI-free (no third-party deps).

## 4. Settings architecture

- `ProfileSettings` (Foundation-only): optional trimmed `displayName`, validated `CurrencyMetadata?` `homeCurrency`, `AppearancePreference` (`system`/`light`/`dark`). Keys: `profile.displayName`, `profile.appearance`, and the unchanged legacy `homeCurrency`.
- `SettingsService` (`@MainActor`): injected `UserDefaults` (`.standard` in production, isolated suites in tests); defensive decoding (malformed appearance → System, empty/unsupported currency → unset, blank name → nil); valid legacy `homeCurrency` reused without migration; `restoreDefaults()` removes only the three Trallet keys; weak-owner observers notify consumers.
- Legacy compatibility decision: `AmountMoneyCell` and `MoneyConversionCell` previously read and **wrote** `homeCurrency` directly (the trip currency and FX origin currency). They now only prefill from `SettingsService` (injected by `NewWalletController`), and the direct writes were removed so the Profile preference is the single owner. Wallet accounting currency, per-wallet home currency, rate snapshots, transactions and totals are never recalculated when the preference changes (tested IDR → SGD).
- DEBUG test seam: `-uitest-defaults-suite <name>` (isolated suite, cleared at launch unless `-uitest-keep-defaults`), compiled out of Release.

## 5. Appearance verification

- Mapping: System → `.unspecified`, Light → `.light`, Dark → `.dark`.
- `SceneDelegate` sets `window.overrideUserInterfaceStyle` before showing the root and updates it from the settings observer. No `preferredColorScheme` modifier exists anywhere; UIKit and hosted SwiftUI share the window trait.
- Automated: `testWindowStyleChangeUpdatesUIKitAndSwiftUITraitsImmediately` hosts a SwiftUI `colorScheme` probe and a UIKit child in a window driven by the real service/observer; it asserts immediate `.dark`/`.light` updates on both and `.unspecified` restoration with System fallback.
- UI: appearance selection applies and persists across relaunch (`testAppearanceSelectionAppliesAndPersists`), and the UI suite passed with the simulator in light appearance plus forced dark screenshots.
- Manual simulator captures: `Reports/screenshots/phase3/phase3-Profile.png` (dark), `phase3-AppearanceDark.png`, `phase3-Profile-AX-Light.png` (light, AX XXXL).
- Not verified: physical device, system launch screen timing under forced dark, Home Screen icon styles (OS-controlled and intentionally not forced).

## 6. Privacy and reset behavior

### Privacy statements (verified against implementation)

`PrivacyView` states: data stored on-device; no account/analytics/tracking; receipts and location optional and permission requested only when used; core tracking works offline with Apple Maps network used only for place search; exports/shares are copies outside Trallet; device backups may contain Trallet data and are not changed by reset. No encryption guarantees or "never uses networking" claims were made. `Info.plist` camera string typo fixed ("transaceion"); location string rewritten to optional-use wording. `PrivacyInfo.xcprivacy` unchanged (no tracking, no collected types, UserDefaults CA92.1).

### Reset contract

| Data | Deleted by reset | Mechanism |
|---|---|---|
| Active and archived wallets, transactions, opening entries, budgets, saved locations, receipt attachments (rows and external blobs) | Yes | `CoreDataLedgerRepository.deleteAllLedgerData()` — explicit fetch/delete of `Wallet`, `Transaction`, `Attachment` and one `save()` (single transaction); rollback on failure; post-save zero-count verification |
| App-owned pre-migration backup (`Application Support/TralletBackup`) | Yes | `AppOwnedFileCleanup.removeFinancialBackups(forStoreAt:)` |
| Profile preferences (`profile.displayName`, `profile.appearance`, legacy `homeCurrency`) | Yes | `SettingsService.restoreDefaults()` (key-by-key) |
| Store file, backfill markers | No (kept) | Avoids store replacement; markers remain valid for the empty store |
| Exports/shared copies, OS backups, unrelated UserDefaults keys | No | Outside app ownership; tested and disclosed |

- Sequence and failure behavior: delete ledger (single save) → journal `reset.cleanupPending` → restore defaults → clean backup directory. Outcomes: `.completed`; `.completedWithWarnings(count)` when file cleanup fails (preferences already reset, journal retained, retry finishes cleanup); `.ledgerDeletionFailed` when the save fails (rollback, nothing deleted, preferences untouched, no journal, retry-safe); `.verificationFailed` if rows remain after a committed save; `.alreadyInProgress` for re-entry; `.storageUnavailable` when storage is not ready.
- The reset is explicitly **not** presented as atomic across stores; the journal and outcome types report the real partial state. Interrupted reset: after a committed deletion, the next launch resumes file/preference cleanup only (`resumePendingCleanupIfNeeded`); an uncommitted reset leaves all records intact and needs fresh confirmation.
- Concurrency/serialization: all repository mutations and reset run synchronously on the main thread against the single view context; `isResetting` plus `.alreadyInProgress` reject re-entry; post-reset mutations by stale screens resolve by UUID and fail with `.notFound`.
- Post-reset UI: `TabContainerView` selects Wallets and regenerates `TripWalletsSwiftUIWrapper` (fresh helper/repository, empty caches, empty state), preferences return to defaults (appearance → System via the window observer), and wallet creation works immediately. Verified by unit tests and the `testResetCancelPreservesDataAndConfirmResets` UI journey (cancel keeps data; confirm empties; new-wallet form opens; relaunch still empty).
- Model discovery: `Transaction.parentWallet` and `Attachment.transaction` are required relationships in `Trallet2`, so validated saves cannot commit orphan rows; the reset still deletes every entity explicitly.

## 7. Budget implementation

- Persistence: existing v2 `Wallet.budgetMinor` (optional Int64) and `setBudget(id:budget: Money?)`. Phase 3 added a repository guard rejecting `minorUnits <= 0` with `.validation(.nonPositiveAmount)`; archived rejection and currency-mismatch validation were already present. No schema change.
- Editor: `BudgetView` + `BudgetViewModel` (SwiftUI, presented as a `UIHostingController` sheet from `WalletDetailController`, own `NavigationStack`). Shows wallet name/currency/committed spending/current budget, decimal-pad amount field with currency code, inline validation, live `BudgetProgressCard` preview, Save (`PrimaryActionButton`) and alert-confirmed Remove Budget. Archived wallets are read-only in the UI and rejected in the repository.
- Draft handling: parses with `Money.parse(allowsNegative: false)` at the wallet currency scale using an injected locale (no rounding/truncation); Save disabled when empty/invalid/unchanged or while saving; failed saves keep the committed budget and the draft and allow retry; Cancel prompts when edits are unsaved and interactive dismissal is disabled on edits; removal preserves wallet and transactions.
- Summary: `BudgetProgress` computes `percentUsed` as a `Decimal` ratio (rounded once to 2 dp, banker's) and clamps only `visualProgress`; `BudgetProgressCard` renders budget/spent/bar/status text and a combined VoiceOver label including "Read-only." when archived. `WalletDetailController` hosts it through `UIHostingConfiguration` in a new `BudgetSummaryRow` between the status card and the history title, rebuilding from `cdHelper.walletSnapshot` on each reload; tap opens the editor for active wallets; dismissal (button or interactive) calls `reloadTable()`.
- Wallet list: unchanged by decision (see §13).

## 8. UIKit and SwiftUI interoperability

- Tab shell remains `UIHostingController(TabContainerView)`; Wallets keeps the existing UIKit navigation embedded through `UIViewControllerRepresentable`; Profile is a SwiftUI `NavigationStack`; the budget editor and filter sheet are modally presented `UIHostingController`s with their own navigation stacks; the budget summary embeds SwiftUI inside a UIKit table cell via `UIHostingConfiguration`. One navigation owner per flow, no nested navigation bars.
- Dependencies flow explicitly: `AppDelegate.environment` → `TabContainerView` → Profile tab/`TripWalletsSwiftUIWrapper` → UIKit view controllers → cells; `CoreDataHelper.ledgerRepository` feeds the budget view model. `@Observable` is used for `ProfileViewModel`, `BudgetViewModel`, `DataResetService`.
- State propagation: appearance via window trait; budget summary via existing `reloadTable`/`reloadData` paths after transactions, archive/restore and editor dismissal; reset via `resetGeneration`.

## 9. Financial correctness evidence

Worked example reproduced in `BudgetEditorTests.testFundingIsExcludedFromBudgetConsumption` and `testBudgetRecalculatesAfterTransactionCreateEditAndDelete`:

| Step | Cash available | Total trip spend | Budget remaining | Used |
|---|---:|---:|---:|---:|
| Opening 500, top-up 100, cash 75, card 50, budget 400 | 525.00 | 125.00 | 275.00 | 31.25% |
| Cash expense edited 75 → 80 | 520.00 | 130.00 | 270.00 | 32.5% |
| Card expense 50 deleted | 520.00 | 80.00 | 320.00 | 20% |

Also verified: opening balance and top-ups excluded from spend; budgets never alter cash/card totals or ledger entries; over-budget 112.5% with bar clamped to full while `overBudget`/remaining/amount stay exact (USD 50 over for 450/400); exact consumption status; currency precision USD/SGD/IDR/JPY/KWD; mismatch rejection; all money in Int64 minor units with `Decimal` ratios only.

## 10. Build results

| Command | Result |
|---|---|
| `xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED (no new warnings) |
| `xcodebuild -project Trallet.xcodeproj -scheme Trallet -configuration Release -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` | BUILD SUCCEEDED (pre-existing warnings only: legacy transformables, v1 inverse, storyboard Dynamic Type, AppIntents notice) |
| `xcrun xcresulttool export attachments` | 6 Phase 3 screenshots exported to `Reports/screenshots/phase3/` |

## 11. Automated test results

Baseline before changes: 170 tests, 0 failures (146 unit/integration + 24 UI).

After Phase 3 (`xcodebuild ... test` on the simulator above):

| Suite | Tests | Result |
|---|---:|---|
| `ProfileSettingsTests` | 13 | Pass |
| `AppearancePreferenceTests` | 3 | Pass |
| `BudgetProgressTests` | 9 | Pass |
| `BudgetEditorTests` | 19 | Pass |
| `DataResetTests` | 16 | Pass |
| Existing unit/integration suites | 146 | Pass |
| **TralletTests total** | **206** | **0 failures** |
| `Phase3UITests` (profile, currency, appearance, about/privacy, reset cancel/confirm, budget create/edit/remove, archived budget) | 8 | Pass (default size; Profile + budget journey also pass at AX XXXL in light appearance) |
| Existing UI suites (transaction edit, legacy flows, Phase 2) | 24 | Pass |
| **TralletUITests total** | **32** | **0 failures** |

Existing coverage was preserved; the only existing-test change was updating `LegacyFlowUITests.testEmptyStateAndTabNavigation`, which previously asserted the Profile placeholder text "Feature under development" (now asserts the Profile navigation bar and reset row). No assertions were weakened.

## 12. Accessibility findings

- Verified on simulator: Profile, About, Privacy, currency/appearance lists and budget editor/summary render and operate at standard text and `accessibility-extra-extra-extra-large`; text wraps in cards and rows; scrolling reaches all controls; UI journeys pass at AX XXXL after scroll-aware test helpers were added.
- Dark and light appearance captured (`Reports/screenshots/phase3/`); tab bar uses the existing iOS 26 Liquid Glass/floating presentation with the brand `BackgroundColor` behind it.
- VoiceOver: the budget card and no-budget prompt expose single combined elements with explicit amount, percentage, remaining/over-budget and read-only wording; no color-only status. Not traversed with a real VoiceOver session.
- Not run: VoiceOver traversal, increased-contrast rendering, Reduce Motion toggle, iPad/landscape layouts, physical device.

## 13. Synthetic screenshots

`Reports/screenshots/phase3/` (all from isolated synthetic UI-test stores and an isolated defaults suite):

- `phase3-Profile.png` — Profile (system dark appearance)
- `phase3-ProfileAfterReset.png` — Profile after confirmed reset (defaults restored)
- `phase3-AppearanceDark.png` — Appearance screen with Dark selected
- `phase3-About.png` — About screen with bundle-derived version
- `phase3-BudgetWithinLimit.png` — wallet detail with budget 400 / spent 35 (8.75% used, USD 365.00 left)
- `phase3-BudgetExceeded.png` — budget 20 / spent 35 (175% used, USD 15.00 over budget, bar full)
- `phase3-Profile-AX-Light.png`, `phase3-BudgetWithinLimit-AX-Light.png`, `phase3-BudgetExceeded-AX-Light.png` — light appearance at largest accessibility text size

## 14. Known limitations

- Wallet list cards do not show budget information. `WalletCell` is a fixed 116 pt storyboard prototype with a static, non-scaling "Current Balance:" caption; adding budget text would reduce readability at accessibility sizes and require storyboard layout changes. Budget status is shown on the wallet detail screen.
- The system launch screen and Home Screen icon remain controlled by iOS; forcing Dark while the system is Light shows the system launch background before the in-app splash applies the preference.
- `UIUserInterfaceStyle` cannot theme system-owned remote UI (for example, the system share sheet), which follows the device appearance.
- Budget deletion at scale loads rows into the context for a single save; acceptable for personal tracking, not benchmarked at 1,000+ records.
- `Info.plist` still lists the legacy `armv7` required capability (recorded as D-08 under T2.2; not changed in Phase 3).
- Phase 2 manual accessibility/appearance sign-off remains open; Phase 3 verified only the screens it added or touched.
- Pre-existing warnings (3 legacy transformable attributes, v1 missing inverse, storyboard Dynamic Type, AppIntents notice) are unchanged.

## 15. Outstanding maintainer actions

1. Review the Phase 3 diff and authorize a commit/push if desired (all changes are uncommitted on `main`).
2. Confirm the documented decisions if different behavior is preferred: removal of legacy `homeCurrency` write-back in wallet forms; no budget info on wallet list cards; inclusion of the pre-migration backup in reset; modal-sheet budget editor.
3. Remove the legacy `armv7` capability (D-08) if agreed; rotate the previously exposed FX credential (already removed from code).
4. Manual accessibility/appearance pass on device (VoiceOver, increased contrast, Reduce Motion, iPad/landscape) for Phase 2 and Phase 3 screens.
5. **Do not begin Phase 4 without explicit approval.**

## 16. Phase 3 exit assessment

All Phase 3 acceptance criteria and exit gates in PHASES.md are satisfied by implementation and automated evidence, with manual device accessibility checks listed as open maintainer actions (consistent with prior phases). Phase 3 is reported **complete** at the implementation/verification level; Phase 4 has not been started.
