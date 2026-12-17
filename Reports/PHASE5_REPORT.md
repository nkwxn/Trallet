# Phase 5 Report — Quality Hardening

Date: 2026-12-17
Starting commit: `b774349` (`main`, "Commit Phase 4")
Environment: Xcode 27.3 (27C47), macOS 27.3, iPhone 17 simulator (iOS 27.3, UDID `CA7C63A6-172A-4F15-A26D-4D131798A40D`)
Status: **Implementation complete for independent engineering work; Phase 5 not fully complete.** Remote CI execution, physical-device performance/accessibility/airplane-mode verification, UIKit localization extraction, credential rotation and participant usability sessions remain pending maintainer/human involvement. Changes are left uncommitted; no commit/push/merge/signing change was made.

## Executive summary

Phase 5 added reproducible CI/build tooling, expanded UI and unit regression coverage, introduced simulator performance benchmarks for 0/100/1,000-transaction datasets, fixed four discovered defects (including two accessibility/privacy findings and a date-filter defect), added base-value hardenings for accessibility/localization/privacy, and prepared the complete formative usability study kit.

- **Baseline:** 264 unit/integration tests passed (existing UI suite historically 38; not re-run before changes). Working tree already contained uncommitted S015–S018 changes plus test/project edits, including a weakened footer regression test and `DEVELOPMENT_TEAM` entries; the footer regression was reconciled back to the DESIGN contract without reverting maintainer UI fixes.
- **Final local verification (Xcode 27.3 / iPhone 17 iOS 27.3):**
  - Debug simulator build: `BUILD SUCCEEDED` (`Scripts/ci.sh build`).
  - Release simulator build: `BUILD SUCCEEDED` (`Scripts/ci.sh release`).
  - Unit/integration: **279 tests, 0 failures** (`Scripts/ci.sh unit`), including new performance, localization and privacy/offline suites.
  - CI UI smoke subset: **7 tests, 0 failures** (`Scripts/ci.sh ui-smoke`), with `.xcresult`/sanitized log artifacts.
  - Complete UI regression: **45 tests, 0 failures**, executed by class on the same build (`LegacyFlowUITests` 14, `Phase2UITests` 7, `Phase3UITests` 8, `Phase4UITests` 6, `TransactionEditUITests` 3, `Phase5UITests` 5 including screenshot capture, `PerformanceUITests` 2).
  - Privacy manifest `plutil -lint`: OK; app-icon generator `--validate`: OK; simulator appearance/content size restored (light/large).
- **Defects resolved:** D5-1 date-range Apply ignored displayed defaults (High); D5-2 filter target below 44 pt (High); D5-3 footer regression/test mismatch and archived footer visibility (Medium); D5-4 privacy manifest missing FileTimestamp declaration (High).
- **Pending gates:** T5.1 remote GitHub Actions run; T5.3 named physical-device verification; T5.4 manual VoiceOver/Increase Contrast/iPad/landscape/airplane-mode checks and UIKit/Storyboard localization extraction; T5.5 at least five consenting participant sessions; maintainer credential rotation and decisions on open items (see defect log).

## Completed and pending task IDs

| Task | Status | Evidence / pending item |
|---|---|---|
| T5.1 CI and build reproducibility | Implemented; unchecked pending remote run | `.github/workflows/ci.yml`, `Scripts/ci.sh`, `Reports/CI_REPRODUCIBILITY.md`; local build/release/unit/UI-smoke reproduced with artifacts. Remote CI requires maintainer commit/push. |
| T5.2 Full UI regression | **Complete** | `Phase5UITests`, `PerformanceUITests`, existing 38 UI tests; complete suite 45/45 passed. No production data/network used. |
| T5.3 Performance and reliability | Benchmarks + simulator measurements complete; unchecked pending physical device | `PerformanceTests` (6), `PerformanceUITests` (2); physical-device gate and procedure documented in report. |
| T5.4 Accessibility, localization, privacy | Substantial implementation; unchecked pending manual/UIKit extraction | 44pt filter + passing automated audit; `Localizable.xcstrings`; locale tests; privacy manifest FileTimestamp fix; privacy/offline tests; matrix below. |
| T5.5 Usability and bug triage | Materials + internal walkthrough complete; unchecked pending participants | `Reports/usability/*`, `Reports/PHASE5_DEFECT_LOG.md`; no participant data collected. |

## CI configuration and execution status

- `.github/workflows/ci.yml`:
  - triggers on `pull_request` targeting `main` and `workflow_dispatch`;
  - `permissions: contents: read`;
  - `concurrency` per ref with `cancel-in-progress: true`;
  - job `runs-on: macos-26`, `timeout-minutes: 45`;
  - steps: checkout, Xcode/simulator selection + Debug build, unit/integration, UI smoke, environment recording, `actions/upload-artifact@v4` for `*.xcresult`, sanitized `*.log`, `destination.txt`, `environment.txt` (`if: always()`), and explicit failure propagation.
- `Scripts/ci.sh`:
  - selects the highest `/Applications/Xcode*.app` with major >= 18 (or `DEVELOPER_DIR`), prints `xcodebuild -version`;
  - discovers an available iPhone simulator with iOS 18+ using `xcrun simctl list devices available -j`, records device/UDID/runtime, boots it (no hardcoded UUID);
  - runs `xcodebuild` with `CODE_SIGNING_ALLOWED=NO` and writes result bundles/logs to `build/ci-results/` (Git-ignored);
  - modes: `build`, `release`, `unit`, `ui-smoke`, `ui-full`, `all`;
  - UI smoke subset: Legacy empty-state/tab + cash expense, Phase2 floating add form, Phase3 profile + budget journey, Phase4 insights + CSV export, Phase5 not in smoke (full local suite keeps cost lower).
- Local reproduction:
  - `Scripts/ci.sh build` → exit 0, `BUILD SUCCEEDED`
  - `Scripts/ci.sh release` → exit 0, `BUILD SUCCEEDED`
  - `Scripts/ci.sh unit` → exit 0, 279 tests, 0 failures
  - `Scripts/ci.sh ui-smoke` → exit 0, 7 tests, 0 failures; `ui-smoke.xcresult` and sanitized `ui-smoke.log` created
- **Remote execution:** not run because no commit/push was authorized. YAML validated locally. Maintainer action: commit/push and confirm the pull-request check and uploaded artifacts.

## Regression test coverage and results

New/updated tests:

- `TralletTests/PerformanceTests.swift` (6):
  - dataset boundary reconciliation for empty/100/1,000 transactions;
  - normal transaction save timing assertion (< 500 ms) on simulator;
  - save, history+filter, ledger/report aggregation and CSV export `XCTClockMetric`/`XCTMemoryMetric` measurements.
- `TralletTests/LocalizationTests.swift` (5): bundled compiled English catalog; locale-aware money formatting/parsing for en_US, en_SG, id_ID, ja_JP and KWD/JPY scales; accessibility money string; currency metadata availability.
- `TralletTests/PrivacyAndOfflineTests.swift` (4): PrivacyInfo manifest required-reason/non-tracking validation; Info.plist permission strings/no ATS exceptions/launch config; offline manual-FX transaction/budget/report/CSV flow; owned UserDefaults keys/no secrets.
- `TralletUITests/Phase5UITests.swift` (5):
  - duplicate-named wallets remain independent and persist after relaunch;
  - combined type/category/payment/date-range filter apply, cancel preservation, empty results, reset restoration (regression for D5-1);
  - invalid amount preserves draft, creates no transaction; opening balance entry has no delete action;
  - automated accessibility audit (`.hitRegion`, `.sufficientElementDescription`) on Profile and wallet detail (regression for D5-2);
  - synthetic screenshot capture (`Reports/screenshots/phase5/`).
- `TralletUITests/PerformanceUITests.swift` (2): `XCTApplicationLaunchMetric` and clock metric to usable wallet list.
- `TralletTests/DesignSystemTests.swift`: footer regression restored to DESIGN contract (18 pt standard, 56 pt final, archived/empty hidden and collapsed) without weakening assertions.
- `TralletUITests/Phase2UITests.swift`: updated comment for the 44 pt filter control; assertion unchanged.
- `TralletUITests/LegacyFlowUITests.swift`: removed stale commented-out Analysis-tab lines (tab was already commented out in the pre-existing `TabContainerView` working tree).

Complete UI test result: **45 tests, 0 failures**. Existing journeys cover wallet lifecycle/archive/restore/delete/relaunch, cash/card/top-up entry, edit/delete/cancel, duplicate saves, history grouping/search/footer, budgets within/over/archive/remove, profile appearance/name/currency/reset, Insights values/unknown dates/partial rates/AX XXXL/archived, CSV export/confirmation/share cancel, and TransactionEdit. New tests fill duplicate-name persistence, combined filter/date/empty/cancel/reset, invalid amount/opening protection, accessibility audit and benchmarks.

## Performance measurements

Isolated in-memory synthetic datasets: wallet with opening balance + 0/100/1,000 transactions; mixed cash/card kinds; 6 categories; dates across 45 days; realistic notes; synthetic image attachments every 25 rows. Benchmarks use production repository/mapper/calculator/exporter code.

Device/OS: **iPhone 17 Simulator, iOS 27.3** (Xcode 27.3). Physical device was unavailable; simulator values are below but do **not** satisfy the physical-device PRD exit gate.

| Metric (simulator) | Measurement | PRD target | Result |
|---|---|---|---|
| Cold app launch (`XCTApplicationLaunchMetric`) | avg **0.934 s** (0.9568 / 0.9363 / 0.9078) | <= 2 s on physical device | Under target on simulator; physical-device pending |
| Launch-to-usable-list clock metric (includes XCUITest handshake) | avg 3.886 s (4.0535 / 3.7915 / 3.8143) | informational | Harness overhead; not used for PRD gate |
| Normal transaction save (1,000-tx context) | avg **~2 ms** (3.15 / 2.37 / 1.91 ms); median assertion < 500 ms passed | <= 500 ms excluding media/network | Under target |
| History read + combined filter (1,000 tx) | avg **~7.3 ms** (6.17 / 8.11 / 7.58 ms) | responsive scrolling/filtering | Under target |
| Ledger aggregation + spending report (1,000 tx) | avg **~3.8 ms** (3.84 / 3.79 / 3.77 ms) | exactness/fast report | Under target |
| CSV export build (1,000 tx) | avg **~12 ms** (12.85 / 11.28 / 11.94 ms) | exact/offline | Under target |
| Peak physical memory during benchmarks | **~64–66 MB** | no unbounded growth | Bounded in 3-iteration runs |
| Dataset reconciliation (0/100/1,000) | expense count and totals match `LedgerCalculator`/report | no data loss/duplicates | Passed |

No caching or asynchronous rewrite was added because measurements did not indicate a bottleneck; correctness/atomic-write paths were preserved. **Physical-device procedure:** build Debug/Release on a named iPhone with Xcode, run the app with a fresh synthetic 1,000-transaction fixture (or `PerformanceTests` on device via Xcode Test), record a cold launch (terminate app, start stopwatch/Instruments App Launch or XCTest on device) to usable wallet list; time five saves after wallet selection; scroll/filter 1,000 rows; inspect Instruments Allocations/Leaks during history/receipt scrolling; record device model, iOS version and result in this report before checking T5.3.

## Accessibility verification matrix

| Area | Status | Evidence |
|---|---|---|
| Currency/amount VoiceOver labels & accessible formatting | Implemented/tested at formatter level | `LocalizationTests.testAccessibilityStringKeepsCurrencyCodeAndLocaleDigits`; existing `MoneyLabel`/DesignSystem tests |
| Reading order/headings/chart summaries | Implemented in Phase 3/4; device VoiceOver traversal pending | Phase 4 UI tests inspect `InsightsChartSummary`, labels; manual VoiceOver pending |
| Dynamic Type up to AX XXXL | Partially verified | Phase 3 journey at AX XXXL (historical); Phase 4 focused Insights AX XXXL passes; full multi-wallet AX traversal pending |
| 44 pt touch targets | Automated audit passed on Profile + wallet detail | `Phase5UITests.testProfileAndWalletScreensPassAccessibilityAudit`; filter hit target fixed (D5-2) |
| Light/dark contrast / Increase Contrast | Dark/light journeys passed; Increase Contrast manual pending | Phase 3/4 dark runs; manual check pending |
| Reduce Motion | Implemented (splash/budget/insights animations); manual pending | Existing code; device/simulator Reduce Motion check pending |
| Status indicators not color-only | Text labels in rows/cards/badges | Existing tests assert labels/text; manual pending |
| Long categories/wallet names | Covered by Phase 4 long-category layout; manual pending for all screens | `Phase4UITests.testFundingOnlyAndArchivedWalletInsights`, visual pending |
| Keyboard dismissal/interaction | Exercised in transaction/profile UI journeys | Existing UI tests; hardware keyboard/manual pending |
| Safe areas/small-large iPhone/iPad/landscape | iPhone simulator layouts exercised; iPad/landscape pending | Existing tests on iPhone 17; manual iPad/landscape pending |
| Automated audit scope | Passed for `.hitRegion` + `.sufficientElementDescription` on Profile and wallet detail | Phase 5; other screens manual/audit pending |
| Outstanding Phase 2–4 manual checks | Pending | Documented here and in prior reports |

## Localization coverage

- Added `Trallet/Supporting Files/Localizable.xcstrings` as the bundled English baseline String Catalog (compiled to `Localizable.strings` in the app bundle, verified by test). It contains SwiftUI feature strings, accessibility labels, key UIKit alert strings and common labels; source language `en`; `version 1.0`.
- Locale verification: `MoneyFormatter` formatting for en_US, en_SG, id_ID, ja_JP and 3-decimal KWD/zero-decimal JPY; `Money.parse` locale separators and over-precision rejection; invariant CSV contract untouched and verified by existing `CSVExporterTests`.
- Persistent identifiers/enums/schema/CSV columns and monetary precision were not localized or changed.
- **Limitation:** legacy UIKit controllers, storyboards and XIBs largely still use literal strings and are not yet wrapped with `NSLocalizedString`; completing Indonesian localization requires extracting those strings into the catalog. This is recorded as M5-2.

## Privacy and security audit

- `PrivacyInfo.xcprivacy`:
  - `NSPrivacyTracking = false`; tracking domains and collected data types empty;
  - required-reason APIs: `NSPrivacyAccessedAPICategoryUserDefaults` `CA92.1` (app-owned profile settings via `SettingsService`) and **new** `NSPrivacyAccessedAPICategoryFileTimestamp` `C617.1` (`ExportFileStore` reads staging file `contentModificationDate` for stale cleanup);
  - audited source for other required-reason APIs: no disk-space/system-boot-time/active-keyboard API usage found. `plutil -lint` OK; bundled resource test passes.
- `Info.plist`: camera/photo/location usage descriptions present and non-empty; no ATS exceptions; development region en; `UILaunchScreen` uses `BackgroundColor` only.
- Permissions requested only on relevant actions; manual entry works without permissions; location can be typed manually (`PrivacyAndOfflineTests` exercises manual location without permissions).
- Core Data store uses `completeUntilFirstUserAuthentication`; migration backups protected (existing Phase 1 implementation/tests unchanged); receipt attachments stored in app container with complete-until-first-authentication semantics (existing implementation); CSV staging enforces `0600`/file protection and cleanup on cancel/failure/launch/reset; previously shared files preserved (existing `ExportServiceTests`/`DataResetTests`).
- Logging: prior Phase 1 audit replaced data-bearing prints with `AppLog`; Phase 5 audits found no new financial/secret logging and tests/privacy log are synthetic. No network usage or legacy FX call restored; credential not printed/committed. Previously exposed FX credential still requires maintainer-controlled rotation/revocation.
- `armv7` UIRequiredDeviceCapabilities remains unchanged per prior instruction; compatibility implication: declaring `armv7` restricts installation to legacy 32-bit-capable devices and is inconsistent with an iOS 18-only app; remove only with maintainer approval (Phase 6/release decision).
- Offline/denied-permission testing: `PrivacyAndOfflineTests` proves manual FX, expense entry with typed location, budget, report, and CSV generation succeed locally without network services/permissions. Actual airplane-mode manual run remains pending (no network path exists in source; documented in report).

## Usability study materials and actual results

Prepared under `Reports/usability/`:

- `STUDY_PLAN.md` — objective, PRD success criteria, at least five consenting participants, setup and data handling.
- `CONSENT_GUIDANCE.md` — consent script/checklist.
- `TASK_SCRIPT.md` — synthetic Harbor Trip scenario and the eight required tasks.
- `OBSERVATION_CHECKLIST.md` — per-task completion/time/assistance/errors, arithmetic checks, severity quick reference.
- `RESULTS_TEMPLATE.md` — anonymized participant/task table, PRD criteria table, themes/defects; explicitly marked **NOT COLLECTED**.
- `INTERNAL_WALKTHROUGH.md` — engineering self-walkthrough using synthetic fixtures (not participant data).

**Actual participant results:** none collected in this session. No completion rates, timings or quotes are reported; T5.5 remains pending human study execution. Internal walkthrough found D5-1 and D5-2 (both fixed) plus pre-existing Analysis-tab and localization limitations.

## Defects discovered and resolved

Full detail in `Reports/PHASE5_DEFECT_LOG.md`.

- **D5-1 (High, fixed):** Filter sheet date-range toggle applied no filter until a picker was touched. Fixed Apply to resolve displayed default start/end (and swap inverted ranges). Regression: combined filter UI test.
- **D5-2 (High, fixed):** UISearchBar bookmark filter had ~19×22 pt hit area and failed accessibility audit. Fixed with a transparent 44×44 pt overlay button (`filter` identifier, localized label) over the native icon, hiding the system control from accessibility; automated hit-region/description audit passes. Regression: filter and audit UI tests.
- **D5-3 (Medium, fixed):** Footer controller/test/XIB/DESIGN mismatch; archived footer remained visible and an uncommitted test had been weakened. Fixed controller to 18 pt standard / 56 pt final (`FloatingAddButton.diameter`) / hidden collapsed archived+empty, and restored assertions. Regression: `DesignSystemTests`.
- **D5-4 (High, fixed):** Missing `FileTimestamp` required-reason declaration for export staging metadata access. Added `C617.1`; regression test added.

Open items: M5-1 Analysis tab commented out pre-existing; M5-2 UIKit/XIB localization extraction; M5-3 physical-device/manual checks; M5-4 pre-existing warnings; M5-5 uncommitted `DEVELOPMENT_TEAM` additions in project file (preserved, maintainer review); A5-1 FX credential rotation.

## Remaining limitations and maintainer actions

1. Commit/push and verify remote GitHub Actions run/artifacts (T5.1).
2. Run physical-device benchmarks and check PRD performance gate (T5.3); current measurements are simulator-only.
3. Perform manual VoiceOver, Increase Contrast, Reduce Motion, largest Dynamic Type, iPad/landscape, airplane-mode and permission-denied device checks (T5.4); update matrix.
4. Complete UIKit/Storyboard/XIB `NSLocalizedString` extraction for Indonesian localization (T5.4/M5-2).
5. Recruit at least five consenting participants, run the eight-task study, and record actual anonymized results in `RESULTS_TEMPLATE.md` (T5.5).
6. Rotate/revoke the previously exposed FX credential; do not restore the legacy network path or rewrite Git history.
7. Decide on `armv7` capability removal and Analysis-tab placeholder discrepancy (M5-1); review pre-existing `DEVELOPMENT_TEAM` project entries (M5-5).
8. Update/confirm App Store privacy disclosures against the now-declared FileTimestamp API and actual exports (Phase 6).

## Phase 6 readiness assessment

Engineering groundwork for Phase 6 is substantially in place: reproducible builds/CI, green 279 unit + 45 UI regression tests, bounded simulator performance, accessibility fixes, English string catalog, corrected privacy manifest and offline behavior tests. **Phase 6 should not begin until** remote CI passes, physical-device performance/accessibility/airplane-mode checks are recorded, participant usability results meet or have maintainer-approved plans for the PRD criteria, UIKit localization extraction is complete or explicitly deferred, and maintainer security actions (credential rotation, privacy/signing decisions) are done.

## Artifacts

- New/changed source/config: `.github/workflows/ci.yml`, `Scripts/ci.sh`, `Trallet/Controllers/WalletDetailController.swift`, `Trallet/Features/TransactionFilters/TransactionFilterSheet.swift`, `Trallet/Supporting Files/{PrivacyInfo.xcprivacy,Localizable.xcstrings}`, `TralletTests/{PerformanceTests,LocalizationTests,PrivacyAndOfflineTests,DesignSystemTests}.swift`, `TralletUITests/{Phase5UITests,PerformanceUITests,Phase2UITests,LegacyFlowUITests}.swift`, `Trallet.xcodeproj/project.pbxproj`, `TASKS.md`, `PHASES.md`, `ARCHITECTURE.md`, `DESIGN.md`, `MEMORY.md`.
- Reports: `Reports/CI_REPRODUCIBILITY.md`, `Reports/PHASE5_DEFECT_LOG.md`, `Reports/usability/*`, `Reports/screenshots/phase5/{Phase5_WalletDetail,Phase5_Filters,Phase5_BudgetEditor,Phase5_Profile,Phase5_Privacy}.png`.
