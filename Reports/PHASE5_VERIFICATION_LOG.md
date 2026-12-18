# Phase 5 Verification Log (S020)

Date: 2026-12-17
Commit under test: `7af0891` + uncommitted S020 working-tree changes (all changes staged in index at session end; no commit made).
Xcode: 27.3 (27C47) | macOS: 27.3 | Simulator: iPhone 17 (iOS 27.3, `CA7C63A6-172A-4F15-A26D-4D131798A40D`); iPad Pro 11-inch (M5, iOS 27.3, `B32A5367-B407-430E-870A-FA419E5F7199`).
Physical devices: `Nic’s iPhone 12` (27.2.1), `Nic’s iPhone 16` (27.2.1), `Nicholas’s iPhone` (18.7.8) all reported `unavailable`/offline by `xcrun devicectl list devices` and `xcrun xctrace list devices` → no on-device run possible.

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

## Remote CI

- Run `50062678738` (`workflow_dispatch`, head `7af0891`) failed at setup in ~1 s (job `154337312747`, `macos-26`); logs download requires authentication (HTTP 403 unauthenticated); artifact `xcresults-1` had no setup log. Root cause fixed locally (D5-5).
- S020 workflow/script changes are staged but uncommitted; no remote run exists for them yet. Required evidence for T5.1: green run URL on the new commit, SHA, selected Xcode (pin 26.6), simulator device/UDID/runtime from `destination.txt`, and uploaded artifact name.

## Not run / blocked

- Physical-device performance and Instruments memory/leaks (devices offline) — T5.3 pending.
- Physical-device VoiceOver, Reduce Motion, Increase Contrast, airplane mode, denied camera/photo/location manual checklist — T5.4 pending.
- Usability participant sessions (≥5) — T5.5 pending; results intentionally uncollected.
- FX credential rotation (maintainer action A5-1); `armv7` and `DEVELOPMENT_TEAM` decisions; review of 171 pre-existing machine-translated Indonesian catalog entries (M5-6).
