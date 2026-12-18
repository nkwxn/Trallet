# Phase 5 Verification Log (S020)

Date: 2026-12-17
Commit under test: `7af0891` + uncommitted S020 working-tree changes (all changes staged in index at session end; no commit made).
Xcode: 27.3 (27C47) | macOS: 27.3 | Simulator: iPhone 17 (iOS 27.3, `CA7C63A6-172A-4F15-A26D-4D131798A40D`); iPad Pro 11-inch (M5, iOS 27.3, `B32A5367-B407-430E-870A-FA419E5F7199`).
Physical devices (S021, 2026-12-18): `Nic’s iPhone 12` (iPhone 13,2, iOS 27.2.1, dark, light/text Large, Increase Contrast off, Reduce Motion off, VoiceOver off) and `Nicholas’s iPhone` (iPhone 11, iOS 18.7.8, light, VoiceOver off) connected and ran tests serially. `Nic’s iPhone 16` was unavailable. Preflight: Trallet 0.1.0 (5) on both devices was a developer-signed build (`builtByDeveloper=true`); tests install the debug build in place (no uninstall/reset) and launch with `-uitest-store-path` mapped into the app’s temporary directory plus an isolated defaults suite so the default store is never opened. Device identifiers are intentionally omitted from this report.

## Static and configuration checks

| Check | Command | Result |
|---|---|---|
| Shell syntax | `bash -n Scripts/ci.sh` | Pass |
| Workflow YAML | `python3` PyYAML / Ruby YAML parse `.github/workflows/ci.yml` | Pass |
| Xcode selection (unpinned) | `Scripts/ci.sh env` | Pass — picks Xcode 27.3 locally and iPhone 17 iOS 27.3 |
| Xcode selection (pinned match) | `XCODE_VERSION=27.3 Scripts/ci.sh env` | Pass |
| Xcode selection (pinned missing) | `XCODE_VERSION=26.6 Scripts/ci.sh env` | Fails with installed-Xcode list as intended |
| Info.plist lint | `plutil -lint "Trallet/Supporting Files/Info.plist"` | OK |
| Privacy manifest lint | `plutil -lint "Trallet/Supporting Files/PrivacyInfo.xcprivacy"` | OK |
| App icon assets | `python3 Scripts/generate_app_icon.py --validate` | `validation OK: 3 masters, 1024x1024, appearance rules and Contents.json consistent` |
| Catalogs | JSON parse `Localizable.xcstrings` (272 keys), `InfoPlist.xcstrings` (`CFBundleName`, `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`) | OK |
| Usability summary (empty log) | `python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv` | Prints `NOT COLLECTED` and exits 1 (no fabricated data) |
| Source privacy scan | `grep` for `URLSession/URLRequest/dataTask/apiKey/http://` in `Trallet` | No network/credential/ATS references (only plist DOCTYPE) |
| Project settings diff | `git diff` on `project.pbxproj` for deployment target/Swift version/versions/bundle ID/team | No changes to deployment target (18.0), Swift 5 mode, marketing/build versions, bundle ID, or signing settings |

## Builds

| Build | Command | Result |
|---|---|---|
| Debug simulator | `Scripts/ci.sh build` | `BUILD SUCCEEDED` (exit 0) |
| Release simulator | `Scripts/ci.sh release` | `BUILD SUCCEEDED` (exit 0) |

## Unit and integration tests

Command: `Scripts/ci.sh unit`
Result: **282 tests, 0 failures** (9.215 s) — `** TEST SUCCEEDED **`.
Includes `PerformanceTests` (6), `LocalizationTests` (8), `PrivacyAndOfflineTests` (4), `DesignSystemTests`, migration/ledger/export/insights suites.

Repository-level performance measurements (in-memory 1,000-tx fixtures, iPhone 17 simulator iOS 27.3):
- `testTransactionSavePerformanceMetric`: avg ~2 ms (3.15 / 2.37 / 1.91 ms); median `< 500 ms` assertion passes.
- `testTransactionHistoryAndFilterPerformanceForThousandTransactions`: avg ~7.3 ms (6.17 / 8.11 / 7.58 ms).
- `testLedgerAggregationAndReportPerformanceForThousandTransactions`: avg ~3.8 ms (3.84 / 3.79 / 3.77 ms).
- `testCSVExportPerformanceForThousandTransactions`: avg ~12 ms (12.85 / 11.28 / 11.94 ms).
- Peak physical memory in these benchmarks ~64–66 MB; 0/100/1,000 dataset reconciliation passes.

## CI smoke subset

Command: `Scripts/ci.sh ui-smoke`
Result: **7 tests, 0 failures** (216.955 s) — `** TEST SUCCEEDED **`; artifacts `build/ci-results/ui-smoke.xcresult`, sanitized `ui-smoke.log`.

## UI regression tests

Executed by class on the same built product. Simulator iPhone 17 iOS 27.3 unless noted.

| Class | Tests | Result | Evidence |
|---|---|---|---|
| `Phase2UITests` | 7 | Passed (115.4 s) | `/tmp/val-phase2.log` |
| `Phase3UITests` | 8 | Passed (292.8 s) | `/tmp/val-phase3.log` |
| `Phase4UITests` | 6 | Passed (281.8 s) | `/tmp/val-phase4.log` |
| `TransactionEditUITests` | 3 | Passed (80.2 s) | `/tmp/val-edit-offline.log` |
| `PrivacyOfflineUITests` | 2 | Passed (69.1 s) — denied location + manual place save; offline budget | `/tmp/val-edit-offline.log` |
| `Phase5UITests` + `AccessibilityAuditUITests` + `PerformanceUITests` | 15 (6 + 3 + 6) | **Passed 15/15, 0 failures** (`result Passed`) | `build/ci-results/final-ui-phase5-a11y-perf.xcresult` |
| `LegacyFlowUITests` | 14 | **Passed 14/14** on final full-class rerun after test hardening (`result Passed`). Earlier runs: one keyboard-covered-field failure (D5-11 test fix) and one alert-snapshot flake (harden with wait/hittable check); both passed on retest. | `build/ci-results/final-legacy2.xcresult`, `/tmp/val-legacy.log`, `/tmp/cat-test.log` |

### Performance UI measurements (final combined run / prior identical run)

- Cold launch (`XCTApplicationLaunchMetric`): avg **0.905 s** (0.903 / 0.922 / 0.890).
- Launch-to-usable-list clock metric: avg 3.808 s (3.904 / 3.782 / 3.739) — includes XCUITest handshake.
- 1,000-row scroll metric: clock avg 48.6 s for 3 automated swipes; peak physical memory avg 48.3 MB (49.8 / 47.6 / 47.5); physical memory delta negative (~-0.9 MB, no growth).
- End-to-end form + save interaction: avg 16.07 s (16.07 / 15.86 / 16.27) — includes XCUITest navigation/typing/picker automation (repository save commit ~2 ms).
- Rapid double-tap Save: exactly one new row; persists after relaunch. Passed.
- Background/foreground + 2 terminate/relaunch: 4 rows preserved each time. Passed.

## iPad and appearance/accessibility simulator captures

- `Phase5UITests.testCaptureSyntheticScreenshots` and `testCaptureLandscapeWalletScreens` passed on iPad Pro 11-inch (M5) simulator: `build/ci-results/phase5-ipad.xcresult`.
- Captures passed with simulator Light, Dark, Increase Contrast enabled, and content size `accessibility-extra-extra-extra-large`; simulator appearance/content size/increase contrast restored (light / large / disabled).
- Exported screenshots: `Reports/screenshots/phase5/{light,dark,ax-xl,increase-contrast,ipad}_Phase5_*.png`.
- Observation: at AX XXXL, `WalletStatusCell` summary labels truncate (`USD 1…`, `… 565.00`) — open Medium defect M5-7 (see `Reports/PHASE5_DEFECT_LOG.md`).

## Accessibility audits

`AccessibilityAuditUITests` (3 tests) run `.hitRegion`, `.sufficientElementDescription`, `.contrast` on wallet list, New Wallet form, wallet detail, New Transaction, transaction detail, filter sheet, export confirmation alert, Insights, budget editor, Profile, Appearance, Privacy, About, reset confirmation controls. Profile-tab contrast is scoped because the iOS 26 floating glass tab bar overlays auto-scrolled content (token contrast measured ~5.8:1); `.dynamicType` audit excluded after legacy fonts were fixed because SwiftUI button/toolbar/Form wrappers report partial false positives (verified via AX XXXL flows/captures).

## S021 physical-device verification (2026-12-18)

Toolchain: Xcode 27.3 (27C47), macOS 27.3. Build: Debug, working tree at `91a4bb5` + S021 changes (uncommitted). Tests run serially per device with `test-without-building -only-testing:...` using existing team signing; result bundles under `build/ci-results/device/` (local, not committed).

### T5.3 performance and reliability — `TralletUITests/PerformanceUITests` (8 tests)

| Metric | iPhone 12, iOS 27.2.1 | iPhone 11, iOS 18.7.8 | Target | Result |
|---|---:|---:|---|---|
| Result bundle | `iphone12-perf-final-20261218-1310.xcresult` (8/8 passed) | `iphone11-perf-final-20261218-1336.xcresult` (8/8 passed; first attempt failed runner init "Timed out while enabling automation mode", retried successfully) | — | PASS |
| Cold launch `XCTApplicationLaunchMetric` avg (3 samples) | **0.594 s** (0.751/0.519/0.514) | **0.248 s** (0.252/0.246/0.247) | ≤ 2 s | PASS |
| Launch → usable wallet list app signpost avg (3 samples) | **1.154 s** (1.149/1.146/1.166) | **1.095 s** (1.090/1.091/1.103) | ≤ 2 s | PASS |
| Save tap → committed + wallet refreshed signpost avg (5 samples) | **0.0078 s** (8.7/8.1/7.9/7.3/7.1 ms) | **0.0099 s** (9.7/9.1/10.1/10.4/10.0 ms) | ≤ 500 ms | PASS |
| 1,000-row scroll (3 automated swipes) clock avg | 10.236 s | 9.315 s | harness-inclusive (not a user threshold) | Completed; XCUITest gesture overhead dominates |
| 1,000-row scroll peak physical memory avg / delta | **22.03 MB** / −54.6 kB | **22.52 MB** / −16.4 kB | no unbounded growth | PASS (bounded, no growth) |
| Rapid double-tap Save | exactly one new row, persisted after relaunch | same | no duplicates | PASS |
| Background/foreground + 2 terminate/relaunch | 4 rows preserved | 4 rows preserved | no data loss | PASS |
| E2E form fill + save (automation-inclusive) | avg 36.13 s | avg 26.46 s | informational, not the save target | — |

Notes: `LaunchToList` starts in `AppDelegate.didFinishLaunching` and ends when the wallet list appears (`TripWallets.viewDidAppear`); `SaveCommit` starts at Save validation completion (`NewTransactionController.saveDraft`) and ends after `WalletDetail.reloadTable` before the modal dismissal animation (commit + refreshed wallet; sheet animation is system UI). `XCTApplicationLaunchMetric` measures cold launch to first frame. The 1,000-row scroll benchmark launches with DEBUG-only `-uitest-benchmark-hide-table-ax` to avoid XCUITest’s >60 s accessibility snapshot timeout on 1,000 rows (rendering/scrolling unchanged). **NOT RUN:** Instruments Allocations/Leaks trace during repeated receipt viewing (requires human/Instruments session); device-side search/filter UI timing (repository search/filter benchmark ~7 ms measured on simulator only); physical receipt/attachment scroll memory trace. Exact next step: connect iPhone, run Instruments Allocations/Leaks with the DEBUG 1,000-row seed while scrolling and opening receipts, and record results.

### T5.4 localization journeys — `TralletUITests/LocalizationJourneyUITests`

Both tests exercise isolated store: empty state; USD wallet creation; overseas manual-FX wallet (IDR→USD with locale decimal input); FX detail; cash expense + manual location; receipt source sheet; invalid-amount validation/discard alert; card expense add/edit/delete; top-up; search; filters apply/reset; budget; Insights; CSV export alert + share sheet; Profile/About/Privacy/default currency rows.

| Run | Device / language / region formatting | Result | Bundle |
|---|---|---|---|
| English | iPhone 12 (dark), English language, device region dot format | **PASS** (1/1) | `iphone12-l10n-20261218-1352.xcresult` (English passed; initial Indonesian attempt in same bundle failed only on region separator expectation) |
| Indonesian | iPhone 11 (light), Indonesian language, device region comma format (`USD 500,00`, `USD 46,88`, `IDR 500.000,00`) | **PASS** (1/1, 458.8 s) | `iphone11-l10n-clean-20261218-1610.xcresult` |
| Indonesian | iPhone 12 (dark), Indonesian language, device region dot format (`USD 500.00`, `USD 46.88`, `IDR 500,000.00`) — same-device both-language check | **PASS** (1/1, 409.2 s) | `iphone12-l10n-id-20261218-1625.xcresult` |
| Indonesian (simulator, `-AppleLocale id_ID`) | iPhone 17 simulator iOS 27.3 | **PASS** (test runs earlier S021) | — |
| English (simulator) | iPhone 17 simulator | **PASS** | `build/ci-results/l10n-en-sim.xcresult` |

Observed localized device behavior: app language override (`-AppleLanguages (id)`) switches text/UI to Indonesian while number formatting follows the physical device Region (iOS keeps Region separate from Language; simulator honors `-AppleLocale`). iPhone 11 confirmed comma/period Indonesian formatting; iPhone 12 confirmed dot/comma formatting in both languages. Screenshots exported under `Reports/screenshots/phase5/device/` (`iphone11-id_id_*`, `iphone12-en_en_*`, `iphone12-id_id_*`). Persisted category names (`Food`, `Transport`, `Top up`) remain raw stored values by design. `Phase3UITests/testAboutAndPrivacyScreens` passed on iPhone 11 after the iOS 18 safe-area fix (`iphone11-about-retest2-20261218-1525.xcresult`).

### T5.4 offline/denied-permission + accessibility on device

Run on iPhone 12: `PrivacyOfflineUITests` (2) + `AccessibilityAuditUITests` (4) → 5/6 passed in `iphone12-privacy-a11y-20261218-1645.xcresult`; the single failure was the new M5-7 test asserting `565.00` while the device label is `USD 565.00` (test expectation fixed). Retest `testLargestAccessibilityTextWalletSummaryDoesNotTruncate` passed on iPhone 12 (`iphone12-ax-m57-20261218-1705.xcresult`) and iPhone 11 (`iphone11-ax-m57-20261218-1707.xcresult`), 16.35 s / 16.46 s. Passing device coverage: denied location prompt → manual place entry/save; offline budget; accessibility audits (hit-region/description/contrast) across wallet flow/forms/filter/export/Insights/Budget/Profile/Appearance/Privacy/About; reset alert controls. Not run on device: camera permission denial/manual fallback, photo picker selection, actual Airplane Mode, Reset All Data confirmation on device (covered in simulator tests + isolated store), VoiceOver traversal/reading order, Reduce Motion, Increase Contrast, device text-size setting, device rotation/landscape (iPad simulator covered), and physical-device contrast. These remain in `Reports/PHASE5_MANUAL_CHECKLIST.md` as unobserved manual steps; they are not marked passed.


### Simulator regression on final S021 code (iPhone 17 simulator iOS 27.3, Xcode 27.3)

- Unit/integration: **285 tests, 0 failures** (`/tmp/final-unit.log`).
- UI suite by class (`test-without-building`, final app/test build):
  - `LegacyFlowUITests`: **14/14 passed** (308.4 s)
  - `Phase2UITests`: **7/7 passed** after updating the two archive tests for the `WalletOptionsButton` menu introduced in `91a4bb5` (133.7 s; D5-16; pre-fix run had 2 failures from the stale direct nav-bar archive lookup)
  - `Phase3UITests`: **8/8 passed** after updating `testArchivedWalletBudgetIsReadOnly` for the same menu change (308.3 s; D5-16)
  - `Phase4UITests`: **6/6 passed** (286.0 s)
  - `TransactionEditUITests`: **3/3 passed** (81.2 s)
  - `PrivacyOfflineUITests`: **2/2 passed** (66.8 s)
  - `Phase5UITests`: **6/6 passed** (215.0 s)
  - `AccessibilityAuditUITests`: **4/4 passed** (124.5 s; includes M5-7 AX XXXL wallet summary test)
  - `PerformanceUITests`: **8/8 passed** (358.8 s; includes LaunchToList/SaveCommit signpost tests)
  - `LocalizationJourneyUITests`: **2/2 passed** on final code (`build/ci-results/final-l10n-sim.xcresult`, result `Passed`, 2 passed / 0 failed — English and Indonesian on iPhone 17 simulator)
- `git diff --check`: clean (exit 0) after documentation/source changes.

## Remote CI

- Run `50062678738` (`workflow_dispatch`, head `7af0891`) failed at setup in ~1 s (job `154337312747`, `macos-26`); logs download requires authentication (HTTP 403 unauthenticated); artifact `xcresults-1` had no setup log. Root cause fixed locally (D5-5).
- S020 workflow/script changes are staged but uncommitted; no remote run exists for them yet. Required evidence for T5.1: green run URL on the new commit, SHA, selected Xcode (pin 26.6), simulator device/UDID/runtime from `destination.txt`, and uploaded artifact name.

## Not run / blocked (updated S021)

- Instruments Allocations/Leaks trace during repeated receipt viewing; device-side search/filter UI timing; list is in T5.3 section above — T5.3 remains unchecked.
- Physical-device VoiceOver traversal, Reduce Motion, Increase Contrast, Airplane Mode, denied camera/photo permissions, device text-size/rotation and device Region setting checks — T5.4 remains unchecked.
- Usability participant sessions (≥5) — T5.5 pending; results intentionally uncollected. Scoring script fixed and 16 fixture tests pass.
- FX credential rotation (maintainer action A5-1); `armv7` and `DEVELOPMENT_TEAM` decisions remain maintainer actions. M5-6 resolved in S021 (all 276 catalog keys en+id translated); maintainer linguistic review recommended.
- T5.1 remote CI evidence (2026-12-18 CI #2) is recorded in TASKS.md; S021 report/runner-wording follow-up remains in reports below this historical section.

## T5.6 iPhone Duo verification (2026-12-18, S022)

- Environment: branch `main`, HEAD `91a4bb5` + uncommitted changes; Xcode 27.3 (27C47), SDK 27.3; Duo iOS 27.3 (24C64) `76EA14D3-F4B9-4266-9948-B92D648F1F5C`; standard iPhone 17 `CA7C63A6-172A-4F15-A26D-4D131798A40D` (iOS 27.3) and iPad Pro 11-inch (M5) `B32A5367-B407-430E-870A-FA419E5F7199` (iOS 27.3).
- Build: `xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=76EA14D3-F4B9-4266-9948-B92D648F1F5C' -derivedDataPath build/DerivedData-duo CODE_SIGNING_ALLOWED=NO build` → `BUILD SUCCEEDED` (`build/duo-baseline-build.log`).
- Unit/integration on Duo: **286 tests, 0 failures** (`build/duo-unit.log`, `build/duo-unit.xcresult`), including `FoldableCompatibilityTests.testDuoFixtureTotalsAndSingleUpdatePreserveAttachmentAndOpeningEntry`.
- Duo UI (new `FoldableCompatibilityUITests`, isolated `-uitest-seed-duo` store/defaults): `testHingePosesDisplaysAndRotationsKeepLayoutUsable` PASS (64.3 s); `testEditAcrossFoldPreservesDraftReceiptTotalsSaveCancelAndRelaunch` PASS (226.8 s); `testDraftsSelectionSearchFiltersSortingAndScrollSurviveResizing` PASS (132.3 s); `testWalletOptionsArchiveRestoreReceiptGridExportAndProfileAcrossDisplays` PASS (171.6 s); `testLocalizationAppearanceAndTextSizeOnBothDisplays` PASS (354.1 s, 8 en/id × light/dark × default/AX XXXL configs on both displays); `testAccessibilityAuditOnOuterAndInnerDisplays` PASS (24.6 s); `testLargestAccessibilityTextWalletSummaryOnOuterDisplay` PASS (15.5 s); `Phase4UITests.testInsightsSupportsLargestAccessibilityTextSize` PASS (30.3 s); `testCaptureCandidatesForT5_6e` PASS (126.6 s via `Scripts/capture_duo_screenshots.sh`). Logs/result bundles in `build/`.
- Standard regressions: iPhone 17 9 targeted UI tests 0 failures (`build/iphone17-regression.log/.xcresult`); iPad Pro 11-inch (M5) 9 targeted UI tests 0 failures (`build/ipad-regression.log/.xcresult`). Set: Phase5 accessibility audit; Phase4 Insights acceptance, CSV export, Insights AX; TransactionEdit 3; M5-7 AX; Phase2 Archive/Restore.
- Screenshot checks (`sips -g pixelWidth -g pixelHeight -g hasAlpha`): `Reports/screenshots/phase5/iphone-duo/outer/{en,id}-wallet-detail-portrait.png` 1398×2034, `hasAlpha: no`, 3 samples; `inner/{en,id}-insights-portrait.png` 2007×2853, `hasAlpha: no`, 3 samples. Raw native captures (alpha yes) kept in `qa/raw/`; only BGRA→8-bit RGB lossless conversion, no resize/crop.
- Not run: Device Hub tent/book/laptop pose names, inner Split View drag-resize on both sides with sheets open, export share popover resize. Manual steps in `Reports/PHASE5_MANUAL_CHECKLIST.md`; T5.6b and parent T5.6 remain open.
