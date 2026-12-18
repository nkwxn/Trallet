# Phase 5 Defect Log

All defects discovered during Phase 5 are listed with reproduction, root cause,
severity, fix and regression coverage. Severity levels follow the task brief:
Critical (data loss/financial/security/unusable), High (broken core workflow,
persistent crash, major accessibility barrier), Medium (workaround available),
Low (minor visual/non-blocking).

## D5-1 — Enabling a date range in the filter sheet applied no date filter

- **Severity:** High (broken core history workflow; workaround was to touch a date picker)
- **Reproduction:** Wallet detail → filter button → toggle "Use date range" → Apply without editing the date pickers. Rows were not filtered by the displayed dates.
- **Root cause:** The date pickers displayed `today` as a fallback for nil `startDate`/`endDate`, but the Apply action copied nil values into `applied.startDate/endDate` when `usesDateRange` was true; `TransactionQueryMatcher` therefore had no date bound.
- **Fix:** `TransactionFilterSheet` now resolves nil bounds to the displayed `startOfDay(for: Date())` before applying (and swaps an inverted range).
- **Regression:** `Phase5UITests.testCombinedFiltersApplyCancelResetAndEmptyResults` combines type/category/payment/date range, asserts the empty-results state, cancel preservation and reset restoration.
- **Status:** Fixed and verified on simulator.

## D5-2 — Filter control in search bar below 44 pt touch target

- **Severity:** High (major accessibility barrier on a core history control; automated accessibility audit failure)
- **Reproduction:** Open a wallet → run XCUITest `performAccessibilityAudit` with `.hitRegion` on `Profile` and wallet detail. Audit reported "Hit area is too small" for the system bookmark button in the search field.
- **Root cause:** `UISearchBar.showsBookmarkButton` on iOS 26/27 provides a tap target smaller than 44 pt.
- **Fix:** `WalletDetailController` uses a custom 44×44 pt trailing `UIButton` in `searchTextField.rightView`, using the same filter icons, active-state icon, accessibility identifier `filter` and localized label. Removed the bookmark callback path.
- **Regression:** `Phase5UITests.testProfileAndWalletScreensPassAccessibilityAudit` performs `.hitRegion` and `.sufficientElementDescription` audits on Profile and wallet detail; `Phase5UITests` filter test and existing `Phase2UITests` use the `filter` control.
- **Status:** Fixed and verified on simulator.

## D5-3 — Transaction footer sizing/archived-footer regression mismatch

- **Severity:** Medium (visual spacing and archived read-only presentation; existing regression test contradicted DESIGN.md and main controller)
- **Reproduction:** Existing `DesignSystemTests` expected standard 18 pt footer, 56 pt final footer and hidden archived footers, while the working controller returned 20 pt/80 pt and a visible footer for archived wallets; uncommitted test edits had been weakened to match the regression instead of DESIGN.
- **Root cause:** Prior footer bug-fix iterations changed controller sizing (S016–S018) without reconciling the controller, XIB and regression expectations; uncommitted test edits masked the discrepancy.
- **Fix:** Controller constants now use 18 pt for earlier groups and `FloatingAddButton.diameter` (56 pt) for the final visible group; archived and empty search results return no footer view and collapse height to `leastNonzeroMagnitude`; restored wallets regain footers. Test asserts all of these states and actual heights.
- **Regression:** `DesignSystemTests.testOnlyLastTransactionHistoryFooterMatchesAddButtonAndFootersCollapseWhenArchived`; existing Phase 2 archive/restore and no-results UI tests.
- **Status:** Fixed and verified; XIB inner height is 18 pt matching the standard footer.

## D5-4 — Privacy manifest missing FileTimestamp required-reason API

- **Severity:** High (privacy/compliance exposure; export staging file metadata accessed without declared reason)
- **Reproduction:** Audit `PrivacyInfo.xcprivacy` against source: `ExportFileStore` calls `resourceValues(forKeys: [.contentModificationDateKey])`, but the manifest declared only UserDefaults `CA92.1`.
- **Root cause:** Manifest was not updated when export stale-file cleanup added file timestamp access.
- **Fix:** Added `NSPrivacyAccessedAPICategoryFileTimestamp` with reason `C617.1` (timestamps of files inside the app container). The manifest remains non-tracking, collects no data and contains no unknown required-reason APIs.
- **Regression:** `PrivacyAndOfflineTests.testPrivacyManifestDeclaresRequiredReasonAPIsAndNoTracking` and bundled resource test.
- **Status:** Fixed and verified; plutil lint passes.



## Phase 5 completion session defects (2026-12-17, S020)

### D5-5 — Remote CI setup step failed; setup failures left no log artifact

- **Severity:** High (CI gate blocked; failure reason not observable)
- **Reproduction:** GitHub Actions run `50062678738` (`workflow_dispatch`, head `7af0891`) failed at "Select Xcode and discover simulator" within ~1 s; the uploaded artifact contained no step log because logging began only inside `run_xcodebuild`.
- **Root cause:** `select_xcode` parsed `xcodebuild -version` with `awk '/^Xcode /{print $2; exit}'` under `set -o pipefail`; `awk` exiting after the first line can SIGPIPE `xcodebuild` (exit 141), aborting the script silently. The same early-exit pipeline risk existed for version sorting. No step-level logs were teed to the artifact directory.
- **Fix:** Pure-bash parsing of `xcodebuild -version` (no pipeline), `|| true` guards around probe commands, portable version sort, `XCODE_VERSION` exact pin with explicit failure + installed list, `env` mode writing `DEVELOPER_DIR` to `$GITHUB_ENV`, workflow step logs tee'd to `build/ci-results/step-*.log` and all artifacts uploaded always. Workflow now also triggers on `push` to `main` and pins `XCODE_VERSION: "26.6"` (macos-26 arm64 image default Xcode).
- **Regression:** Local `Scripts/ci.sh env` (unpinned, pinned-match, pinned-missing paths), `bash -n`, YAML parse, and `Scripts/ci.sh unit` pass. Remote rerun on the new commit remains pending maintainer push.

### D5-6 — Legacy UIKit screens did not support Dynamic Type (and storyboard warning)

- **Severity:** High (major accessibility barrier across wallet/transaction legacy screens)
- **Reproduction:** `AccessibilityAuditUITests` `.dynamicType` reported fixed fonts on wallet list, New Wallet, wallet detail, transaction detail, New Transaction and budget form; `xcodebuild` emitted `TransactionHistoryCell.xib: Dynamic Type text style` warnings (including `D4R-xF-bhw`).
- **Root cause:** Storyboard/XIB labels, text fields and buttons used fixed `system`/`boldSystem` point sizes without `adjustsFontForContentSizeCategory`; the decorative 50 pt wallet thumbnail glyph opted into Dynamic Type despite a fixed 97 pt frame; a few cells configured fonts in code without `AppTypography`; `UICTFontTextStyleLargeTitle` is not a valid IB style name (correct name is `UICTFontTextStyleTitle0`).
- **Fix:** Converted non-decorative storyboard/XIB fonts to `UICTFontTextStyle*` styles and enabled `adjustsFontForContentSizeCategory`; opted fixed glyphs (wallet thumbnail, emoji picker preview/buttons) out; applied `AppTypography.apply` in `WalletCell.awakeFromNib`; restored transaction detail large title using `UICTFontTextStyleTitle0`; `AppTypography.rowButton` uses `.headline`.
- **Regression:** `AccessibilityAuditUITests` across wallet flow/Insights/Profile stack; largest accessibility text size simulator run (`Phase5UITests` at AX XXXL) passes; ibtool Dynamic Type warnings gone.

### D5-7 — Contrast failures on legacy/SwiftUI text and disabled controls

- **Severity:** High (low-contrast text and disabled button)
- **Reproduction:** Contrast audit reported: orange payment-method label (`Cash`) on light background; system-red `Reset All Data`; disabled `Save Budget` (white on light grey); default grey Form section headers/footers on the custom background (`Wallet`, `About`, appearance/currency footers, budget helper). Budget UI screenshot confirmed unreadable disabled button.
- **Root cause:** Storyboard accent color used for text; SwiftUI system red tint on custom background; `borderedProminent` disabled dimming; default system secondary color on `AppColors.background`; form helper/footer Texts without explicit accessible color.
- **Fix:** Payment method text uses `AppColors.primaryTextUIColor`; reset text uses `AppColors.expenseText`; `PrimaryActionButton` uses `PrimaryActionButtonStyle` with high-contrast disabled state (`primaryText` on `borderSubtle`); added `FormSectionHeader` (subheadline + `AppColors.secondaryText`) and styled all section headers/footers/helper texts; moved budget helper into section content; replaced `LabeledContent(value:)` rows with explicit HStack rows using semantic fonts. Reverted toolbar `.buttonStyle(.plain)` experiments that truncated buttons on iPad.
- **Regression:** Contrast audit passes on wallet list/forms/detail/filter/export/Insights/alerts. Profile stack contrast audit is scoped to hit-region/description because the floating glass tab bar overlays auto-scrolled content; token contrast (5.8:1 secondary on background) was measured from rendered pixels.
- **Status:** Fixed; verified by audit and simulator screenshots.

### D5-8 — Missing accessibility descriptions on text fields and form tables

- **Severity:** High (unlabeled inputs for VoiceOver)
- **Reproduction:** `.sufficientElementDescription` audit reported `This UITableView is missing useful accessibility information` on wallet list/New Wallet, and `OrangeBorderTextField` (amount/notes fields) had no description; New Transaction/Detail field labels.
- **Fix:** Added accessibility labels to wallet list, New Wallet and transaction form table views; `TransactionAmountSpentCell` labels amount field with currency (`Amount in %@`); `TransactionNotesCell` labels notes field; transaction detail payment label localized.
- **Regression:** `AccessibilityAuditUITests` passes hit-region/description across all primary screens.

### D5-9 — iPad layout/automation findings

- **Severity:** Medium
- **Findings and actions:**
  - iPadOS collapses the inline search bar into a Search button; the filter is reachable after tapping Search. `Phase5UITests.openFilters` and the audit test now handle this (verified with iPad portrait/landscape screenshots).
  - Filter sheet Cancel on iPad form sheet did not dismiss when XCUITest tapped the reported button frame; a tap at the visible top-leading button coordinate fired `onCancel` (verified via temporary log) and dismissed. This is an XCUITest/accessibility-frame offset on the iPad form sheet, not an app hit-testing failure; test uses the visible coordinate fallback.
  - WalletDetail filter presentation now dismisses from the presenting controller (`self.dismiss`) rather than via a captured hosting-controller variable.
  - Profile/Accessibility lists gained a bottom safe-area inset so the last rows can scroll above the floating tab bar.
- **Regression:** iPad screenshot capture test and landscape test pass (`Reports/screenshots/phase5/`).

### D5-10 — Unused photo-library permission disclosure

- **Severity:** Medium (privacy disclosure did not match behavior)
- **Reproduction:** `Info.plist` declared `NSPhotoLibraryUsageDescription`, but receipts use `PHPicker` (no photo-library authorization) and no `PHPhotoLibrary`/`UIImagePickerController(.photoLibrary)` call exists.
- **Fix:** Removed the unused key; added `InfoPlist.xcstrings` English baseline for camera and location usage descriptions; `PrivacyAndOfflineTests` now asserts camera/location descriptions exist and the photo-library key is absent; `LocalizationTests` verifies compiled `en.lproj/InfoPlist.strings`.
- **Status:** Fixed and tested.

### D5-11 — Keyboard-covered field in legacy UI test after Dynamic Type font changes

- **Severity:** Low (test robustness, not app defect)
- **Reproduction:** `LegacyFlowUITests.testCreditCardWalletCreationShowsCardRow` tapped the credit-card limit field while the keyboard covered it after row height changes, failing "keyboard focus" synthesis.
- **Fix:** Test scrolls the form (`app.swipeUp()`) when the keyboard is visible before tapping the limit field; assertions unchanged.
- **Status:** Fixed; test passes.

## S021 physical-device verification defects (2026-12-18)

### D5-12 — 1,000-transaction wallet blocked the main thread for seconds

- **Severity:** High (history opening unresponsive on physical iPhone; XCUITest snapshots timed out)
- **Reproduction:** `PerformanceUITests/testScrollingThousandTransactionsMetric` on iPhone 12: after tapping the seeded 1,000-transaction wallet, XCUITest could not obtain an idle app/accessibility snapshot for >60 s. Simulator instrumentation showed `viewDidAppear` 6.08 s after `viewDidLoad`.
- **Root cause:** (1) `WalletDetailController.sections`/`headers` were computed properties that re-fetched, filtered, sorted and grouped all transactions on every table data-source callback (thousands of full re-aggregations). (2) `UITableView.estimatedRowHeight` was `-1` (automaticDimension) with automatic rows, so all 1,001 row heights were measured up front.
- **Fix:** Added `CoreDataHelper.transactionSectionSnapshot` and cached `cachedSections`/`cachedHeaders` in `WalletDetailController`, refreshed once on load, search, filter, sort and data reload; set `tableView.rowHeight = .automaticDimension` with `estimatedRowHeight = 96` so height measurement is lazy. The underlying wallet list is now refreshed before the new-transaction sheet dismissal completes.
- **Regression/measurement:** Simulator `refreshSections` 0.003 s for 1,001 rows; `viewDidAppear` dropped 6.08 s → 0.58 s. Device `PerformanceUITests` scrolling test passes on both iPhones; 1,000-row swipe memory peak ~22 MB with no growth. Added DEBUG-only `PerformanceSignposts` (`LaunchToList`, `SaveCommit`) and tests; launch-to-list 1.154 s (iPhone 12) / 1.095 s (iPhone 11), save commit+refresh 8 ms / 10 ms.

### D5-13 — Indonesian localization was incomplete and unreviewed (M5-6)

- **Severity:** High (mixed-language UI, missing/stale machine translations, untranslated UIKit concatenations)
- **Reproduction:** Indonesian device/simulator journey before fixes: 101 of 272 catalog keys had no Indonesian value; 171 existing values were `machine_translated`; Insights concatenated English fragments; `Main.storyboard` had no `id` localization; `Wallet` manual FX and amount fields parsed with POSIX `.` only.
- **Fix:** Reviewed and completed `Localizable.xcstrings` to 276 keys with `en` + `id` values in `translated` state (format-specifier parity enforced by test); corrected existing translations (e.g. “Default Home Currency” → “Mata Uang Utama Bawaan”); added `Trallet/Views/id.lproj/Main.strings` for storyboard labels/buttons; completed `InfoPlist.xcstrings` Indonesian camera/location strings; localized Insights undated-expense and expense-count format strings and `Uncategorized`; localized legacy wallet input parsing (`AmountMoneyCell`, `MoneyConversionCell`) with `Money.parse(locale: .current)` and locale-aware `Decimal`.
- **Verification:** 16/16 usability script fixtures, `LocalizationTests` 11 tests, Indonesian and English `LocalizationJourneyUITests` pass on iPhone 11 (Indonesian, 458.8 s), iPhone 12 (English earlier; Indonesian after region-aware expectation, 409.2 s) and simulator; concrete examples verified: iPhone 11 (ID region) `USD 500,00`, `USD 46,88`, `IDR 500.000,00`; iPhone 12 (non-ID region with Indonesian language) correctly uses its device region format (`USD 500.00`, `USD 46.88`), proving Region is separate from Language. Category names remain persisted data (English defaults) by design.
- **Status:** Fixed; M5-6 resolved. Note: app language launch override changes language while number formatting follows the device Region on physical iOS (simulator honors `-AppleLocale`); tests pass `TEST_RUNNER_TRALLET_DECIMAL_SEPARATOR` on device to assert the device’s region format.

### D5-14 — iOS 18 Profile “About” row not opening

- **Severity:** High (Profile → About inaccessible on iOS 18 device; also blocked `Phase3UITests.testAboutAndPrivacyScreens`)
- **Reproduction:** On iPhone 11 (iOS 18.7.8), tapping `ProfileAboutRow` synthesized an event but stayed on Profile. UI hierarchy showed the row’s accessibility frame ~45 pt above its visible position; existing About test failed at `navigationBars["About"]`.
- **Root cause:** The unconditional `.safeAreaInset(edge: .bottom)` clear spacer added for the iOS 26 floating glass tab bar shifted SwiftUI Form row accessibility frames on iOS 18 where the standard tab bar already insets content; taps landed on the footer.
- **Fix:** Apply the bottom inset only when `#available(iOS 26.0, *)` (and keep `allowsHitTesting(false)`). iOS 26/27 content still clears the floating tab bar; iOS 18 uses its native inset.
- **Verification:** `Phase3UITests/testAboutAndPrivacyScreens` passes on iPhone 11 (27.2 s); localized journeys About/Privacy steps pass on both devices.

### M5-7 — FIXED: Wallet status summary truncation at largest Dynamic Type

- **Original issue:** `WalletStatusCell` labels truncated (`USD 1…`, `Total E…`, `… 565.00`) at AX XXXL.
- **Fix:** Removed fixed currency widths in the storyboard; enabled multi-line labels (`numberOfLines = 0`); added trailing constraints for amounts; made the redeemed-limit and totals stack relayout vertically at accessibility sizes with dynamic heights and strong constraint outlets (weak outlets would deallocate when deactivated); storyboard “Wallet Status” wraps.
- **Verification:** `AccessibilityAuditUITests.testLargestAccessibilityTextWalletSummaryDoesNotTruncate` passes on simulator and on iPhone 12 + iPhone 11 (16.35 s / 16.46 s) with screenshots `Reports/screenshots/phase5/device/iphone{12,11}-ax_M5_7_WalletSummary.png`. Full AX screenshot in `Reports/screenshots/phase5/ax-xl_Phase5_WalletDetail.png` (recaptured after fix).
- **Status:** Fixed and retested on both devices.

### D5-15 — Device UI-test harness/isolation hardening (test-infrastructure)

- **Severity:** Medium (verification reliability, not end-user defect)
- **Changes:**
  - `AppDelegate.debugStoreURLOverride()` maps the UI-test store to the app’s own temporary directory (keeping the unique filename) so physical devices never depend on the test runner’s sandbox; default store is never opened by UI tests.
  - `PerformanceUITests` supports a DEBUG-only `-uitest-benchmark-hide-table-ax` flag used only with the 1,000-transaction seed so XCUITest snapshots do not time out; rendering/scrolling unchanged.
  - Added `-project ./Trallet.xcodeproj` invocation locally to avoid a concurrent T5.6 session’s `pkill -f "xcodebuild -project Trallet"` (workspace coordination only).
  - iOS 18-compatible alert keyboard dismissal (coordinate tap on alert title), Profile row label assertions, share-sheet dismissal fallback/relaunch verification, and region-separator override for device runs.
- **Verification:** All device runs use isolated temporary stores/defaults; no uninstall/reset performed; existing developer-signed Trallet installs were upgraded in place (preflight: `builtByDeveloper=true`, 0.1.0 build 5).

### M5-7 — Wallet status summary truncates at the largest accessibility text size

- **Severity:** Medium (degraded at maximum Dynamic Type; workaround: smaller text size; summary values are also reachable from history)
- **Reproduction:** Set simulator content size to `accessibility-extra-extra-extra-large`, open any wallet. `Reports/screenshots/phase5/ax-xl_Phase5_WalletDetail.png` shows `USD 1…`, `Total E…`, `… 565.00` in `WalletStatusCell`.
- **Root cause:** Storyboard `WalletStatusCell` lays out status/balance/income/expense labels in fixed horizontal columns whose margins do not reflow at accessibility sizes.
- **Status:** Open; requires a responsive layout pass (wrap/stack summary columns at accessibility sizes). Captured as remaining T5.4 work; no data/arithmetic impact.


### D5-16 — Phase 2 archive UI tests stale after Archive moved into options menu

- **Severity:** Medium (test maintenance; regression suite red after commit `91a4bb5`, app behavior intentional)
- **Reproduction:** `Phase2UITests` archive tests and `Phase3UITests.testArchivedWalletBudgetIsReadOnly` looked for `WalletArchiveButton` directly in the navigation bar; commit `91a4bb5` moved Archive into the grouped `WalletOptionsButton` menu.
- **Fix:** Added `tapArchiveFromWalletMenu()` helpers (open `WalletOptionsButton` then tap `WalletArchiveButton`) in Phase2 and Phase3 tests; archived title/read-only/add-button/budget assertions preserved.
- **Status:** Test-only fix; rerun result recorded in `Reports/PHASE5_VERIFICATION_LOG.md`.

## T5.6 iPhone Duo compatibility defects (2026-12-18)

### D5-17 — Receipt grids used load-time sizes and hid existing receipts in edit

- **Severity:** Medium (receipt thumbnails did not adapt after folding/rotation; editing an existing receipt showed an empty attachment grid)
- **Reproduction:** On iPhone Duo, open Transaction Detail for a synthetic receipt on inner and fold to outer: the collection used the item size computed once in `viewDidLoad`; `AttachmentCell` sized its collection and fixed height from `awakeFromNib`, and `NewTransactionController` had `cell.imgArray = attachments` commented out.
- **Root cause:** `UICollectionViewFlowLayout.itemSize` was computed from a stale load-time width in `TransactionDetailController` and `AttachmentCell`; the edit form never supplied persisted receipts to the reuse cell.
- **Fix:** Made both grids conform to `UICollectionViewDelegateFlowLayout` and compute square tiles from current collection bounds; `AttachmentCell` derives its height from a width aspect constraint (0.25) and invalidates layout on width change. Restored `cell.imgArray = attachments` (with reload in `didSet`). Added flow-layout invalidation when bounds change.
- **Verification:** `FoldableCompatibilityUITests.testWalletOptionsArchiveRestoreReceiptGridExportAndProfileAcrossDisplays` confirmed receipt tiles fit and resize differently between outer (50 pt at the old build; now adaptive) and inner; edit form shows the persisted receipt; `TralletTests.FoldableCompatibilityTests` confirms attachment count survives the single update.
- **Status:** Fixed; retested on Duo and standard iPhone/iPad regressions.

### D5-18 — Reused `WalletStatusCell` could hide Total Income/Expense after reload

- **Severity:** Medium (cash status totals disappeared after returning from a Credit Card status context or reload)
- **Reproduction:** `WalletStatusCell.totalsHidden` was set to `true` for `.cc` but never reset for `.cash`. Opening Transaction Detail, editing and returning reloaded cells in a reuse order that hid the cash totals stack (`WalletStatusTotalExpense` did not exist).
- **Fix:** Reset `totalsHidden = false` for `.cash` in `enumWalletStat` before `updateAccessibilityLayout()`.
- **Verification:** Duo continuity test (`testEditAcrossFoldPreservesDraftReceiptTotalsSaveCancelAndRelaunch`) now passes through save, cancel and relaunch; totals remain visible.
- **Status:** Fixed; retested.

### D5-19 — M5-7 still clipped the cash balance at AX XXXL on Duo outer width

- **Severity:** Medium (largest Dynamic Type amount clipped on the 466 pt outer display)
- **Reproduction:** AX XXXL on outer display showed `USD 565.` for the synthetic Audit Trip and on Duo seed the trailing digits of `525.00` could clip because the currency label and single-word amount shared one horizontal line.
- **Fix:** At accessibility sizes `updateBalanceText` combines the currency code and amount in one wrapping label (space gives a wrap opportunity) while leaving the currency label empty; restores separate labels at default sizes. Added `FoldableCompatibilityUITests.testLargestAccessibilityTextWalletSummaryOnOuterDisplay` (screenshot `Duo_outer_M5_7_AX_XXXL`).
- **Verification:** Balance label contains full `525.00` without ellipsis; totals remain complete; `AccessibilityAuditUITests.testLargestAccessibilityTextWalletSummaryDoesNotTruncate` passes on Duo outer; standard iPhone 17 and iPad regressions pass.
- **Status:** Fixed; M5-7 retested on Duo outer and standard simulators.

### D5-20 — Payment method action sheet lacked a popover anchor on regular width

- **Severity:** High (crash/invalid presentation when tapping Payment Method on Duo inner display / iPad regular width)
- **Reproduction:** `NewTransactionController.tableView(_:didSelectRowAt:)` row 4 presented a `.actionSheet` UIAlertController without setting `popoverPresentationController.sourceView/sourceRect`. On compact-width phones UIKit presents a sheet, but on Duo inner regular width / iPad it requires an anchor.
- **Fix:** Anchor the payment method action sheet to the current table row rect via `popover.sourceView = tableView`, `sourceRect = tableView.rectForRow(at: indexPath)`; Location options already had an anchor.
- **Verification:** `testDraftsSelectionSearchFiltersSortingAndScrollSurviveResizing` opens the payment method and location pickers on Duo inner; both present, select Credit Card and cancel without a crash. Standard iPad regression `Phase4UITests`/`TransactionEditUITests` pass.
- **Status:** Fixed; retested on Duo and iPad.

### D5-21 — Insights dated summary remained English in Indonesian mode

- **Severity:** Low (mixed-language caption in the Insights chart card on Indonesian screenshots)
- **Reproduction:** Indonesian inner screenshot showed “Dated expenses total USD 125,00 across 2 days, from 17 Des 2026 to 18 Des 2026.” because `datedSummary` returned hardcoded English interpolations.
- **Fix:** Added `en`/`id` catalog keys `"Dated expenses total %@ on %@."` and `"Dated expenses total %@ across %ld days, from %@ to %@."` with matching format specifiers and replaced the interpolations with `String(format: NSLocalizedString(...))`.
- **Verification:** `LocalizationTests` (in the 286-test Duo unit run) pass; recaptured `Reports/screenshots/phase5/iphone-duo/inner/id-insights-portrait.png` reviewed with fully Indonesian caption.
- **Status:** Fixed; retested through the full Duo capture run.

## Open lower-severity / non-code items (maintainer review)

| ID | Severity | Item | Status |
|---|---|---|---|
| M5-1 | Medium | Analysis tab is commented out in the pre-existing working tree; PRD/DESIGN mention a placeholder tab. | Preserved existing behavior; maintainer decision required. |
| M5-2 | Medium | Legacy UIKit/storyboard localization extraction was completed in S021 (Controllers/DesignSystem/Services/Domain + `id.lproj/Main.strings`); English and Indonesian verified on devices. | Resolved in S021. |
| M5-3 | Medium | Physical-device launch/save/scroll/AX-size and localization journeys verified in S021 on iPhone 12 (iOS 27.2.1, dark) and iPhone 11 (iOS 18.7.8, light). VoiceOver traversal, Reduce Motion, Increase Contrast, Airplane Mode, denied camera/photo and device Region checks still require human observation. | Partially verified; manual checklist remains open. |
| M5-4 | Low | Pre-existing warnings (3 legacy transformable attributes, v1 missing inverse, storyboard Dynamic Type, AppIntents notice). | Documented residual; no schema edits. |
| M5-5 | Low | `DEVELOPMENT_TEAM` settings on app/test targets (committed in `7af0891`) were preserved; not changed. A team ID is not a secret and device/TestFlight builds need it. | Recommended to keep; maintainer confirmation. |
| M5-6 | Medium | Resolved in S021: catalog reviewed/completed to 276 keys, all `translated` en+id; removed `machine_translated` states; tests enforce no missing/review states and format parity. | Resolved; maintainer linguistic review still recommended before release. |
| A5-1 | Maintainer action | Previously exposed FX credential must be rotated/revoked by maintainer; code no longer contains or calls it and Git history is untouched. | Pending maintainer. |
