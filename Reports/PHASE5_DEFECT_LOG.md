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

## Open lower-severity / non-code items (maintainer review)

| ID | Severity | Item | Status |
|---|---|---|---|
| M5-1 | Medium | Analysis tab is commented out in the pre-existing working tree; PRD/DESIGN mention a placeholder tab. | Preserved existing behavior; maintainer decision required. |
| M5-2 | Medium | Legacy UIKit controllers/storyboards/XIBs are not yet wrapped with `NSLocalizedString`; catalog covers SwiftUI features and key legacy strings only. | Future localization extraction pending. |
| M5-3 | Medium | Physical-device launch timing, VoiceOver traversal, Increase Contrast, iPad/landscape and full AX-size flow verification not possible in simulator-only environment. | Manual procedure documented; pending. |
| M5-4 | Low | Pre-existing warnings (3 legacy transformable attributes, v1 missing inverse, storyboard Dynamic Type, AppIntents notice). | Documented residual; no schema edits. |
| M5-5 | Low | Existing uncommitted `DEVELOPMENT_TEAM` additions on test targets in `project.pbxproj` were preserved from the working tree; signing settings were not changed. | Maintainer review before commit. |
| A5-1 | Maintainer action | Previously exposed FX credential must be rotated/revoked by maintainer; code no longer contains or calls it and Git history is untouched. | Pending maintainer. |
