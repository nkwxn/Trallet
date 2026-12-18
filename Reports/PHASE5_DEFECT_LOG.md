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

### M5-7 — Wallet status summary truncates at the largest accessibility text size

- **Severity:** Medium (degraded at maximum Dynamic Type; workaround: smaller text size; summary values are also reachable from history)
- **Reproduction:** Set simulator content size to `accessibility-extra-extra-extra-large`, open any wallet. `Reports/screenshots/phase5/ax-xl_Phase5_WalletDetail.png` shows `USD 1…`, `Total E…`, `… 565.00` in `WalletStatusCell`.
- **Root cause:** Storyboard `WalletStatusCell` lays out status/balance/income/expense labels in fixed horizontal columns whose margins do not reflow at accessibility sizes.
- **Status:** Open; requires a responsive layout pass (wrap/stack summary columns at accessibility sizes). Captured as remaining T5.4 work; no data/arithmetic impact.

## Open lower-severity / non-code items (maintainer review)

| ID | Severity | Item | Status |
|---|---|---|---|
| M5-1 | Medium | Analysis tab is commented out in the pre-existing working tree; PRD/DESIGN mention a placeholder tab. | Preserved existing behavior; maintainer decision required. |
| M5-2 | Medium | Legacy UIKit controllers/storyboards/XIBs are not yet wrapped with `NSLocalizedString`; catalog covers SwiftUI features and key legacy strings only. | Future localization extraction pending. |
| M5-3 | Medium | Physical-device launch timing, VoiceOver traversal, Increase Contrast, iPad/landscape and full AX-size flow verification not possible in simulator-only environment. | Manual procedure documented; pending. |
| M5-4 | Low | Pre-existing warnings (3 legacy transformable attributes, v1 missing inverse, storyboard Dynamic Type, AppIntents notice). | Documented residual; no schema edits. |
| M5-5 | Low | `DEVELOPMENT_TEAM` settings on app/test targets (committed in `7af0891`) were preserved; not changed. A team ID is not a secret and device/TestFlight builds need it. | Recommended to keep; maintainer confirmation. |
| M5-6 | Medium | `Localizable.xcstrings` already contains 171 `machine_translated` Indonesian values from the pre-existing commit. They are unreviewed machine translations; English remains the source/baseline and all keys exist in English. | Review translations or remove `id` entries before shipping Indonesian; do not ship unreviewed translations. |
| A5-1 | Maintainer action | Previously exposed FX credential must be rotated/revoked by maintainer; code no longer contains or calls it and Git history is untouched. | Pending maintainer. |
