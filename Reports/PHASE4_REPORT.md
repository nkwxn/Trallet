# Phase 4 Report — Insights and Export

Date: 2026-12-17
Starting commit: `52e2968` (`main`, clean)
Scope: T4.1 Reporting aggregation, T4.2 SwiftUI Insights, T4.3 CSV export
Status: Phase 4 complete; changes left uncommitted (no commit/push authorized)

## Executive summary

Phase 4 turns each wallet ledger into a read-only spending report and a secure, wallet-scoped CSV export.

- A Foundation-only reporting engine derives category, calendar-day, payment-method, unknown-date and stored-rate coverage metrics from the authoritative `LedgerCalculator` totals using checked `Money` arithmetic.
- A SwiftUI Insights screen is pushed from a new wallet options menu. It uses Swift Charts, the existing design system, explicit empty/loading/error/archived/unknown-date/missing-rate states, and refreshes from committed repository data without manual intervention.
- An injected CSV export service writes a complete, deterministic 15-column wallet history to a protected staging directory. It neutralizes spreadsheet formula prefixes in user text, preserves exact numeric fields, uses native sharing, and cleans up after completion, cancellation, launch and reset.
- No Core Data schema change, migration, storyboard change, asset change, third-party dependency or Analysis-tab change was made.
- Automated verification: **263 unit/integration + 38 UI = 301 tests, 0 failures**. Debug and Release simulator builds succeed. Final Phase 4 UI suites pass in light and dark; a focused accessibility-extra-extra-extra-large Insights journey passes.

A concurrent S013 T3.3 Save-button follow-up touched `BudgetView.swift`, `DesignComponents.swift`, `Phase3UITests.swift`, `TASKS.md` and `MEMORY.md` during this session. Those changes were preserved, were not authored as part of Phase 4, and remained green in the full UI suite.

## Completed tasks

- **T4.1 Reporting aggregation** — complete. Evidence in `TASKS.md`.
- **T4.2 SwiftUI Insights** — complete. Evidence in `TASKS.md`.
- **T4.3 CSV export** — complete. Evidence in `TASKS.md`.
- Phase 4 exit criteria marked complete in `PHASES.md`; architecture/design recorded in `ARCHITECTURE.md` §15 and `DESIGN.md` §12.

## Implementation details

### T4.1 — Reporting engine

Files:

- `Trallet/Domain/Reporting/SpendingReport.swift`
- `Trallet/Domain/Reporting/SpendingReportCalculator.swift`

Behavior:

- Report input is a `WalletSnapshot` plus the complete `[LedgerEntry]` for that wallet and an injected `Calendar`. It never reads active history search/filter state.
- `LedgerCalculator.summary` is called with the wallet currency and no budget/card-limit configuration; its `totalTripSpend`, `cashExpenseTotal` and `cardSpend` are authoritative. Budget data cannot affect reporting.
- Opening balances and top-ups are excluded from categories, days, payment-method totals, percentages and home conversion.
- Category labels are preserved exactly (including custom, legacy, empty and Unicode strings). Sorting is amount descending, then raw label ascending using locale-independent ordering.
- Calendar-day rows use `startOfDay` in the injected calendar (timezone/DST testable), sort chronologically, and omit zero-spend filler days.
- Undated expenses remain in overall spend, category totals, payment-method totals and `undatedExpenseTotal`/`undatedExpenseCount`, but never enter `days` or the chart.
- Percentages are derived once from exact minor-unit ratios using `Decimal`, rounded to two decimal places; chart/bar fractions are display-only values. Zero totals yield `nil` percentages.
- Every aggregation uses checked `Money` addition. Category sum, daily + undated sum and cash + card sum must reconcile to the authoritative total; mismatch throws `SpendingReportError.inconsistentTotals`. Currency mismatches and ledger overflow propagate as typed errors.
- Home coverage uses only per-expense `ExchangeRateSnapshot`s. Snapshots are validated against the accounting currency and converted with `homeAmount(for:)`. Funding snapshots, wallet default rates, Profile preferences and network rates are ignored. Results are:
  - `.complete` when every expense has a valid snapshot in one home currency;
  - `.partial` when some expenses convert in one home currency;
  - `.unavailable(.noStoredRates)` when no expense snapshots exist;
  - `.unavailable(.mixedHomeCurrencies([...]))` when snapshots target different home currencies;
  - `.unavailable(.invalidStoredSnapshot)` for invalid stored rates;
  - `.unavailable(.conversionOverflow)` for per-entry conversion or subtotal overflow;
  - `.unavailable(.noExpenses)` for zero expenses.
- Reports are read-only value types and are not cached or persisted.

### T4.2 — SwiftUI Insights

Files:

- `Trallet/Features/Insights/InsightsViewModel.swift`
- `Trallet/Features/Insights/InsightsView.swift`
- `Trallet/Controllers/WalletDetailController.swift`
- `Trallet/Controllers/TripWallets.swift`
- `Trallet/Features/Tab Container/TabContainerView.swift`

Navigation:

- Wallet detail adds a single `ellipsis.circle` **Wallet options** button between the existing Edit and Archive/Restore items. Existing accessibility identifiers remain intact.
- Menu actions: **Insights** and **Export CSV**. Both work for active and archived wallets.
- Insights is pushed as `UIHostingController<InsightsView>` on the existing wallet navigation stack; it does not create a nested `NavigationStack`.
- A small private hosting-controller wrapper enables large-title mode while Insights is visible and restores the previous navigation-bar preference on pop. No navigation-bar `toolbarBackground` modifier is used, preserving the Phase 3 iOS 27 large-title fix.
- The three-tab layout (Wallets, Analysis, Profile) and the Analysis placeholder are unchanged.

Layout and content:

- Overview card: wallet name, archive badge, accounting currency, “Total trip expenses”, exact `MoneyLabel`, expense count and funding-exclusion note.
- Category card: `CategoryIcon`, category name (wraps; empty displays “Uncategorized”), exact amount, percentage, and horizontal share bar. Rows stack vertically at accessibility sizes.
- Time card: Swift Charts `BarMark` daily bars in chronological order; localized date labels with explicit first/last marks (roughly five labels maximum for long trips); `CODE`-prefixed currency axis values; text summary; per-bar VoiceOver labels/values; unknown-date disclosure tile. If all expenses are undated, the disclosure appears without an empty chart.
- Payment-method card: Cash and Card rows with icons, exact amounts, percentages, share bars and distinct brand tokens (`AppColors.accent` vs `AppColors.primaryText`). Labels prevent color-only meaning.
- Home-currency card:
  - Complete coverage: “Home currency equivalent” with converted total and conversion note.
  - Partial coverage: **“Converted subtotal”** with “X of Y expenses converted using stored exchange rates. This is not the full trip total.”
  - Mixed/invalid/overflow: non-numeric unavailable note.
  - No stored rates: omitted if the wallet has no home-currency metadata; otherwise a non-numeric note explains the missing coverage.
- States: loading, zero/funding-only with `EmptyStateView`, single/multiple expenses, long category names, unknown dates, missing/partial home coverage, archived wallet and repository failure with `InlineErrorView` retry.

Synchronization:

- `InsightsViewModel` is `@MainActor @Observable` with `.loading`, `.loaded(report, wallet)` and `.failed(message)`.
- It loads the wallet and complete ledger from the repository on appearance and whenever the scene becomes active. A fresh model is created for each push, so returning to wallet detail, editing/deleting a transaction and reopening Insights shows the new committed report without a manual refresh.
- A failed refresh discards the previous loaded report; stale totals cannot remain on screen.
- UI tests verify editing a cash expense from USD 75 to USD 80 changes total spend to USD 130, and deleting the card expense changes it to USD 80 immediately on reopen.

### T4.3 — CSV export

Files:

- `Trallet/Services/Export/WalletCSVExporter.swift`
- `Trallet/Services/Export/ExportFileStore.swift`
- `Trallet/Services/Export/ExportService.swift`
- `Trallet/Features/Export/ExportProgressView.swift`
- `Trallet/Features/Export/ExportCoordinator.swift`
- `Trallet/App/AppEnvironment.swift`
- `Trallet/Supporting Files/AppDelegate.swift`
- `Trallet/Features/Profile/PrivacyView.swift`
- `Trallet/Services/DataManagement/DataResetService.swift` (contract comment aligned with staging cleanup)

Column contract (fixed order, 15 columns):

1. `Wallet ID`
2. `Wallet Name`
3. `Transaction ID`
4. `Transaction Date` — ISO 8601 UTC with fractional seconds; blank if undated
5. `Transaction Type` — `openingBalance`, `topUp`, `cashExpense`, `cardExpense`
6. `Category` — exact stored label
7. `Payment Method` — `cash`/`card`; blank for funding
8. `Transaction Amount` — exact fixed-scale decimal in accounting currency
9. `Accounting Currency`
10. `Home Currency` — stored snapshot home code; blank when absent
11. `Exchange Rate` — invariant dot-decimal stored rate; blank when absent
12. `Exchange Rate Source` — stored raw source (currently `manual`); blank when absent
13. `Exchange Rate Timestamp` — ISO 8601 UTC; blank when absent
14. `Home Currency Amount` — exact converted amount at home-currency scale; blank when absent
15. `Notes` — exact text, formula-neutralized and CSV-escaped

Export content:

- Complete wallet history including opening balances and top-ups, scoped by wallet ID.
- Active search, filters and sort are never passed to the exporter.
- Location names, latitude/longitude, receipt images/attachments, internal paths, credentials and other wallets are excluded.
- Rows are deterministic: dated entries oldest first, undated last, then creation time and UUID.
- UTF-8 with no BOM, CRLF row endings, stable headers.
- Exact formatting: money is generated from `Int64` minor units and currency scale (JPY, USD, SGD, IDR and KWD verified) with no grouping; rates preserve the stored `Decimal` exactly. No locale-dependent formatting.
- Missing metadata yields blank cells. Invalid or overflowing stored conversion metadata fails the export instead of emitting a misleading home amount.

CSV security:

- Typed CSV cells separate user text from invariant numeric/identifier fields.
- User text (wallet name, category, notes) is checked for `=`, `+`, `-`, `@`, tab, CR and LF at the prefix and after leading whitespace. Dangerous cells are prefixed with `'` before quoting.
- Embedded commas, quotes, multiline text (LF and CRLF), tabs, Unicode and boundary whitespace are preserved through RFC-style quoting and doubled quotes.
- Amounts, rates, IDs, timestamps, enums and currency codes are never formula-sanitized.

File lifecycle and sharing:

- `ExportFileStore` owns only `tmp/TralletExports/`, created with `completeUntilFirstUserAuthentication`; files are written atomically, protected with `completeUntilFirstUserAuthentication`, and set to owner-only `0600`.
- File names are sanitized and unique (`Trallet-<slug>-<timestamp>-<suffix>.csv`), preventing wallet names from escaping the staging directory.
- Cleanup only enumerates the staging directory. Stale files are removed at cold launch; reset cleans the staging directory and counts leftovers for `DataResetService`; share completion/cancellation/failure removes the staged file. Previously shared copies and unrelated temp files are preserved.
- `ExportService` is injected through `AppEnvironment` and forwarded through `TabContainerView` → `TripWallets` → `WalletDetailController`. It snapshots wallet/ledger values on the main actor, performs encoding/writing off-main, and rejects overlapping requests with `.alreadyInProgress`.
- The wallet menu action shows an explanation alert, then a non-dismissable SwiftUI progress sheet, then a native `UIActivityViewController`. Duplicate requests are blocked by the coordinator, menu state and service. iPad popover anchoring is configured. Failures show a recoverable alert; archived wallets remain exportable. No network path exists and no exported records/notes are logged.
- Privacy screen copy now describes CSV contents/exclusions and states that exported/shared copies survive Reset All Data.

## Files added and modified

### Added — application

- `Trallet/Domain/Reporting/SpendingReport.swift`
- `Trallet/Domain/Reporting/SpendingReportCalculator.swift`
- `Trallet/Features/Insights/InsightsViewModel.swift`
- `Trallet/Features/Insights/InsightsView.swift`
- `Trallet/Services/Export/WalletCSVExporter.swift`
- `Trallet/Services/Export/ExportFileStore.swift`
- `Trallet/Services/Export/ExportService.swift`
- `Trallet/Features/Export/ExportProgressView.swift`
- `Trallet/Features/Export/ExportCoordinator.swift`

### Added — tests and reports

- `TralletTests/SpendingReportTests.swift` — 17 tests
- `TralletTests/InsightsViewModelTests.swift` — 6 tests
- `TralletTests/CSVExporterTests.swift` — 15 tests
- `TralletTests/ExportServiceTests.swift` — 13 tests
- `TralletTests/Phase4IntegrationTests.swift` — 5 tests
- `TralletUITests/Phase4UITests.swift` — 6 tests
- `Reports/PHASE4_REPORT.md`
- `Reports/screenshots/phase4/` — 11 synthetic screenshots

### Modified — Phase 4

- `Trallet/App/AppEnvironment.swift` — export service/store composition and reset staging cleanup
- `Trallet/Supporting Files/AppDelegate.swift` — cold-launch staging cleanup; DEBUG-only Phase 4 seeds
- `Trallet/Controllers/TripWallets.swift` — forward export service
- `Trallet/Controllers/WalletDetailController.swift` — wallet options menu, Insights push, export initiation
- `Trallet/Features/Tab Container/TabContainerView.swift` — pass export service to wallet wrapper
- `Trallet/Features/Profile/PrivacyView.swift` — actual CSV content/exclusion copy
- `Trallet/Services/DataManagement/DataResetService.swift` — cleanup contract comment (shared copies untouched)
- `TralletTests/DataResetTests.swift` — staging cleanup/shared-copy preservation test
- `Trallet.xcodeproj/project.pbxproj` — added source/test file references only; no target/setting changes
- `TASKS.md`, `PHASES.md`, `ARCHITECTURE.md`, `DESIGN.md`, `MEMORY.md`

### Concurrent/external changes preserved (not part of Phase 4)

These appeared in the working tree during development as the S013 T3.3 Save-button follow-up and were intentionally preserved:

- `Trallet/DesignSystem/DesignComponents.swift`
- `Trallet/Features/Budget/BudgetView.swift`
- `TralletUITests/Phase3UITests.swift`
- `MEMORY.md` S013 entry and `TASKS.md` T3.3 evidence

## Architecture decisions

- Reporting lives entirely in `Domain/Reporting`; views format and chart but never compute money.
- Report totals are reconciled to `LedgerCalculator` rather than reimplementing spend classification.
- Reporting uses the full ledger provider, keeping search/filter state out of the financial domain.
- Home coverage never falls back to wallet/profile/network rates; missing coverage is a first-class state and partial coverage is explicitly a subtotal.
- Insights is hosted SwiftUI owned by the existing UIKit navigation stack; no navigation rewrite.
- CSV text is generated by a pure exporter; file storage and sharing are separate injected services so generation, security and cleanup are independently testable.
- Export files are staged in a dedicated protected temp directory; reset/launch cleanup is limited to that staging directory.

## UI/UX decisions

- Insights and Export CSV share one Wallet options menu, preserving existing Edit and Archive/Restore controls.
- Category, payment and chart financial values are always expressed as text/exact amounts, not color or chart shape alone.
- Swift Charts is used only for daily spending, with explicit date marks, currency-coded axis labels, a text summary and per-bar VoiceOver values.
- Unknown-date expenses are disclosed inside the time section and remain in total spend.
- A partial home conversion is titled “Converted subtotal”; the full-trip label is reserved for complete coverage.
- Export requires an explanatory confirmation before progress/sharing; the share sheet is native and cancellation cleans staging.
- The privacy copy now matches actual export behavior and states that shared copies are outside Trallet’s reset scope.

## Privacy and security verification

- **Data scope:** exports include only the selected wallet, all transaction kinds, exact amounts, categories, notes and stored rate metadata. Location names, coordinates, receipts, internal paths and other wallets are excluded and covered by tests.
- **Formula injection:** `WalletCSVExporterTests` covers `=`, `+`, `-`, `@`, tab, CR, LF and CRLF at prefix and after leading whitespace, plus safe text/internal occurrences. Numeric/negative amount fields remain unsanitized.
- **CSV escaping:** round-trip tests cover commas, doubled quotes, multiline LF/CRLF notes, Unicode, boundary whitespace and multiple decimal scales.
- **File protection:** staging directory and files use `completeUntilFirstUserAuthentication`; files are `0600`; names are sanitized; cleanup is scoped to the dedicated directory; tests prove previous shared files and unrelated files survive discard/cleanup/reset.
- **Lifecycle:** single-flight prevents duplicate concurrent generation; stale cleanup runs at cold launch and reset; share completion/cancel cleans staged files; failure paths leave no partial file.
- **Logging:** no export rows, notes or financial values are logged; only error types/counts if any.
- **Offline/network:** reporting and export have no network code path; all operations are local Foundation/Core Data/SwiftUI/UIKit.
- **Reset:** internal staging is cleaned; exported/shared copies outside the app are preserved and disclosed.
- **Secrets/credentials:** no credentials or secrets added; no permissions added.

## Automated test results

### Baseline

Command:

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' \
  CODE_SIGNING_ALLOWED=NO test
```

Result: `TEST SUCCEEDED`, **238 tests, 0 failures** (206 unit/integration + 32 UI).

### Final unit/integration

Command:

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' \
  CODE_SIGNING_ALLOWED=NO -only-testing:TralletTests test
```

Result: `TEST SUCCEEDED`, **263 tests, 0 failures**.

New coverage: 57 tests (17 reporting, 6 Insights view model, 15 CSV exporter, 13 export service, 5 integration, 1 reset staging). The logged CoreData “file is not a database” output is the pre-existing intentional corrupt-store migration test, not a failure.

### Final UI

Command (standard light appearance):

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' \
  CODE_SIGNING_ALLOWED=NO -only-testing:TralletUITests test
```

Result: `TEST SUCCEEDED`, **38 tests, 0 failures** (32 existing + 6 Phase 4), run before the final chart-axis label-only adjustment.

After the chart-axis adjustment, the Phase 4 UI suite was re-run:

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' \
  CODE_SIGNING_ALLOWED=NO -only-testing:TralletUITests/Phase4UITests test
```

- Light appearance: **6 tests, 0 failures**
- Dark appearance (`simctl ui … appearance dark`): **6 tests, 0 failures**
- Focused largest text size (`simctl ui … content_size accessibility-extra-extra-extra-large`, focused single-wallet seed): **1 test passed**

The focus AX test intentionally skips the large-title height assertion because UIKit renders the navigation title inline at accessibility sizes; standard-size tests assert the visible large title (>28 pt).

### Builds

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
# BUILD SUCCEEDED

xcodebuild -project Trallet.xcodeproj -scheme Trallet -configuration Release \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
# BUILD SUCCEEDED
```

## Manual verification results

Simulator: iPhone 18 Pro, iOS 27.2, Xcode 27.3. Simulator appearance/content size restored to light/large after checks.

Verified on simulator:

- Wallet options → Insights from active, archived and funding-only wallets; back navigation returns to wallet detail.
- Acceptance report values and edit/delete refresh journey (USD 125 → 130 → 80).
- Category bars, Swift Charts bars and both date labels (Nov 15/Nov 16), payment-method split, unknown-date disclosure, partial home subtotal and missing-rate note.
- Long custom category wrapping and archived badge.
- Export confirmation alert, progress/share sheet presentation and cancel return.
- Light and dark appearance screenshots; focused AX XXXL screenshot.
- Final screenshots exported to `Reports/screenshots/phase4/`.

Screenshots:

- `InsightsOverview.png`
- `InsightsChartAndPaymentMethods.png`
- `InsightsFundingOnly.png`
- `InsightsArchivedLongCategory.png`
- `InsightsUnknownDates.png`
- `InsightsPartialHomeCoverage.png`
- `ExportConfirmation.png`
- `ExportShareSheet.png`
- `InsightsOverview-Dark.png`
- `InsightsChartAndPaymentMethods-Dark.png`
- `InsightsAccessibilityLarge.png`

Not run / unresolved manual checks:

- Physical-device pass.
- Actual VoiceOver swipe traversal (labels and accessible summaries are asserted in UI tests, not spoken).
- Increased Contrast rendering.
- iPad and landscape layouts (popover anchoring is implemented, not device/UI-tested).
- Airplane-mode manual UI run (offline behavior verified by absence of network code and local tests).
- Full multi-wallet UI suite at AX XXXL (at that size the long wallet list scroll was slow/unstable in the UI test harness; focused AX test passed).

## Known limitations and outstanding maintainer actions

1. **No per-expense rate capture in the UIKit entry flow.** Existing UIKit-created expenses generally have no `rateSnapshot`; only opening balances receive the wallet default snapshot. Therefore Insights home-currency coverage will usually be unavailable for real expense data, and CSV Home Currency/Exchange Rate/Home Currency Amount cells will be blank unless snapshots exist. No fallback to default/current/network rates was added (correct for integrity). Adding rate capture at expense entry is a future product decision beyond Phase 4.
2. **No location names in CSV.** Excluded by approved plan. If desired later, the export disclosure and sanitization/tests must be extended.
3. **Accessibility manual checks remain** (physical VoiceOver, increased contrast, full AX multi-wallet UI pass, iPad/landscape).
4. **CSV BOM/Excel:** export is intentionally UTF-8 without BOM for deterministic round-trip parsing. Legacy spreadsheet import behavior was not tested.
5. **Uncommitted working tree:** Phase 4 and concurrent S013 budget follow-up remain uncommitted; review and commit are maintainer actions.
6. **Xcode project maintenance:** Xcode 27.3 can reorder `project.pbxproj` during builds; final diff is additions only and version/build fields remain 4/0.1.0. Re-check the diff after future builds.

## Phase 5 readiness

Phase 4 is ready for Phase 5 quality hardening:

- **T5.1 CI:** pure `xcodebuild` commands are documented; simulator selection and test result bundles are available.
- **T5.2 Full UI regression:** Phase 4 adds export/share journeys but reset+export combined UI coverage can be extended; existing suites are green.
- **T5.3 Performance:** aggregation is O(n) plus sorting, charts aggregate by day; a 1,000-transaction measurement and background/foreground stress pass remain.
- **T5.4 Accessibility/localization/privacy:** screen content is localized via system formatting but strings are not yet in a String Catalog; device VoiceOver, increased contrast, iPad/landscape and full AX pass remain. Export/security tests provide a foundation for the privacy audit.
- Product decision needed before release: whether to capture per-transaction home-currency rates at entry so home-currency Insights/CSV coverage is meaningful for ordinary users.

No Phase 5 work was started. No commit or push was performed.
