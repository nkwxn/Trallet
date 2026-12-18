# Phase 5 Report — Quality Hardening (Completion Session S020)

Date: 2026-12-17
Starting commit for S020: `7af0891` ("Commit for Phase 5 Progress", `main` = `origin/main`)
Working tree: S020 changes are **uncommitted** (no commit, push, merge or signing change was made).
Primary environment: Xcode 27.3 (27C47), macOS 27.3, iPhone 17 simulator (iOS 27.3, UDID `CA7C63A6-172A-4F15-A26D-4D131798A40D`); secondary iPad Pro 11-inch (M5) simulator (`B32A5367-B407-430E-870A-FA419E5F7199`).
Status: **T5.2 complete; T5.1, T5.3, T5.4, T5.5 implemented as far as engineering can go but unchecked pending maintainer/human gates** (remote CI on the new commit, physical-device performance/accessibility/airplane-mode checks, manual accessibility review, participant sessions, credential rotation and product decisions). See "Task status" for exact missing evidence.

## Executive summary

S020 audited the pushed Phase 5 work, fixed a failing remote CI setup step, completed legacy UIKit localization extraction, expanded accessibility audits and fixed real Dynamic Type/contrast/label/layout defects, added automated offline/denied-permission verification, expanded simulator performance/stress coverage, captured light/dark/Increase Contrast/AX XXXL/iPad screenshots, and prepared usability session tooling. No participant data was fabricated and no unverified task was checked complete.

- **Baseline at `7af0891`:** 279 unit/integration + 45 UI tests passed historically; remote CI run `50062678738` failed at "Select Xcode and discover simulator" in ~1 s with no retained setup log.
- **Final local verification (S020 working tree, Xcode 27.3 / iPhone 17 iOS 27.3):**
  - Debug and Release simulator builds: `BUILD SUCCEEDED` (re-run at final validation; see Verification log).
  - Unit/integration: **282 tests, 0 failures** (`Scripts/ci.sh unit`), including expanded `LocalizationTests` (8), `PrivacyAndOfflineTests` (4) and `PerformanceTests` (6).
  - UI smoke subset: 7 tests passed (`Scripts/ci.sh ui-smoke`, re-run at final validation).
  - Complete UI regression suite: **55 tests** across 9 classes (final results below), including 3 accessibility audit tests, 2 offline/denied-permission tests, 6 expanded performance/stress tests and 6 Phase 5 tests.
- **CI:** local hardening validated; remote run on new commit pending maintainer push (`gh` unauthenticated locally; no push authorized).
- **Physical devices:** `Nic’s iPhone 12`, `Nic’s iPhone 16`, and `Nicholas’s iPhone` were all reported `unavailable`/offline by `devicectl`/`xctrace` during S020; physical-device performance/manual checks remain pending with procedure in `Reports/PHASE5_MANUAL_CHECKLIST.md`.
- **Still open:** T5.1 remote green run; T5.3 physical-device gate; T5.4 manual device checks + M5-7 AX truncation + M5-6 machine-translation review + A5-1 credential rotation + armv7/DEVELOPMENT_TEAM decisions; T5.5 ≥5 participant sessions.

## Task status (acceptance criteria vs evidence)

| Task | Final status | Original acceptance criteria | Remaining work / exact evidence required |
|---|---|---|---|
| T5.1 CI and reproducibility | **Unchecked** | Successful CI run with retained results; no signing secrets; failures visible; reproducible local commands. | Maintainer commit/push of S020 changes; confirm a green run on that commit with run URL, SHA, selected Xcode version (pin 26.6), simulator device/runtime and uploaded artifact names. Logs/artifact download needs `gh auth login`. |
| T5.2 Full UI regression | **Complete** | Full UI suite passes with isolated synthetic data; no real data/network dependence. | None. Revalidated with 55 UI tests (results below). |
| T5.3 Performance and reliability | **Unchecked** | Named physical-device measurements meet PRD targets or approved revision; no data loss/unbounded media memory. | Connect/unlock/trust an iPhone (or run from Xcode), execute on-device `PerformanceUITests` (isolated stores), optionally `PerformanceTests` if no real data on device, Instruments memory/leaks trace, record model, iOS, Xcode, build SHA and values per `Reports/PHASE5_MANUAL_CHECKLIST.md`. |
| T5.4 Accessibility, localization and privacy | **Unchecked** | All PRD accessibility criteria, English String Catalog, locale formats, denied permissions, airplane mode, rotation/devices verified; privacy manifest/permissions/secrets/exports audited; no critical/high issues; disclosures match behavior. | Physical-device VoiceOver/Reduce Motion/Increase Contrast/airplane-mode manual checklist; decide/fix M5-7 (`WalletStatusCell` truncation at AX XXXL); review/remove 171 pre-existing Indonesian machine translations (M5-6); maintainer FX credential rotation (A5-1); approve `armv7` removal and review `DEVELOPMENT_TEAM` (M5-5). All code-side localization, automated audits, offline/denied tests and privacy manifest checks are complete. |
| T5.5 Usability and bug triage | **Unchecked** | ≥5 consenting participants; PRD success criteria evaluated; defects triaged; report small-sample results accurately. | Run 5+ sessions with existing script/consent, record `SESSION_LOG.csv`, run `python3 Scripts/usability_summary.py Reports/usability/SESSION_LOG.csv`, complete results and triage new defects. |

## CI configuration and execution status

- **Workflow (`.github/workflows/ci.yml`):** triggers on `push` to `main`, `pull_request` to `main`, and `workflow_dispatch`; `runs-on: macos-26`; `env: XCODE_VERSION: "26.6"`; `permissions: contents: read`; `concurrency` per ref with `cancel-in-progress`; `timeout-minutes: 45`; steps: checkout → `Scripts/ci.sh env` (setup + destination) → Debug build → unit/integration → UI smoke → environment summary (selected Xcode, `DEVELOPER_DIR`, macOS, destination) → artifact upload (`build/ci-results/**`, `if: always()`) → explicit failure exit. No signing/secrets (`CODE_SIGNING_ALLOWED=NO`).
- **Script (`Scripts/ci.sh`):** modes `env`, `build`, `release`, `unit`, `ui-smoke`, `ui-full`, `all`. Resolves exact `XCODE_VERSION` (fails with installed list if absent), otherwise `DEVELOPER_DIR`, else highest Xcode ≥18; pure-bash `xcodebuild -version` parsing (fixed SIGPIPE under `pipefail`); writes `DEVELOPER_DIR` to `$GITHUB_ENV`; discovers available iOS 18+ iPhone simulator via `xcrun simctl list devices available -j` (no hardcoded UUID), records device/UDID/runtime, boots it; writes `.xcresult` + path-sanitized logs to `build/ci-results/`; failures propagate non-zero.
- **Remote run history:** `https://github.com/nkwxn/Trallet/actions/runs/50062678738` (`workflow_dispatch`, head `7af0891`, job `154337312747`, label `macos-26`) **failed** at "Select Xcode and discover simulator" (~1 s); artifact `xcresults-1` contained no step log. Root cause D5-5 (early-exit `awk` pipeline under `pipefail` could SIGPIPE `xcodebuild`; setup failures were unlogged). S020 fixes are uncommitted; a green run on the new commit is still required for T5.1. `gh auth status` shows not logged in; logs download returned HTTP 403 unauthenticated.
- **Local reproduction:** see `Reports/CI_REPRODUCIBILITY.md` (`Scripts/ci.sh all`, per-stage commands, pinned `XCODE_VERSION=27.3` local check).

## Regression test coverage and results

New/changed tests in S020:

- `LocalizationTests` (8 total): bundled English catalog keys; `InfoPlist.strings` camera/location and absence of photo key; `Main.strings` English baseline; coverage guard that Controllers/DesignSystem/Services/Domain contain no un-wrapped UIKit UI literals and all `NSLocalizedString` source keys exist in the source catalog; locale money/parse checks for en_US/en_SG/id_ID/ja_JP + KWD/JPY scales.
- `PrivacyAndOfflineTests` (4 total): manifest required reasons (UserDefaults `CA92.1`, FileTimestamp `C617.1`) + non-tracking/no collection; Info.plist camera/location present, photo-library key absent, no ATS exceptions; offline manual-FX/entry/budget/report/CSV flow; owned defaults keys/no secrets.
- `AccessibilityAuditUITests` (3): `.hitRegion`, `.sufficientElementDescription`, `.contrast` on wallet list, New Wallet, wallet detail, New Transaction, transaction detail, filter sheet, export alert, Insights, budget editor, Profile stack (About/Appearance/Privacy), reset alert; Profile-stack contrast scoped for floating glass tab bar overlap; iPad search-button fallback.
- `PrivacyOfflineUITests` (2): denies location prompt via springboard, enters manual location, saves expense and verifies history; offline budget save.
- `Phase5UITests` (6): duplicate-named wallet independence + relaunch; combined type/category/payment/date filters apply/cancel/empty/reset; invalid amount draft preservation + opening-balance protection; Profile/wallet-detail hit-region/description audit; synthetic screenshot capture (light/dark/AX/Increase Contrast via simulator settings, iPad); landscape wallet list/detail capture with orientation restore; iPad search-button/coordinate fallback and wait-for-sheet-dismissal robustness.
- `PerformanceUITests` (6): cold-launch `XCTApplicationLaunchMetric` and clock metrics; 1,000-row synthetic wallet swipe clock/memory; E2E form+save timing; rapid double-save dedupe + relaunch; background/foreground + repeated relaunch data preservation; isolated store launch arguments.
- `LegacyFlowUITests`/existing suites: one test made keyboard-aware (D5-11) with assertions unchanged; no other existing assertions weakened. `DesignSystemTests` still asserts footer sizing (18 pt standard / 56 pt final / hidden collapsed archived+empty) and prior fixes (budget save styling, floating button, transaction edit refresh, Profile/Insights titles, reset/export isolation) remain covered.

### Final UI suite results (S020, iPhone 17 iOS 27.3, Xcode 27.3)

Executed by test class against the same built product:

| Class | Tests | Result |
|---|---|---|
| `LegacyFlowUITests` | 14 | **Passed 14/14** on final full-class rerun (`build/ci-results/final-legacy2.xcresult`); D5-11 keyboard-aware fix and alert-tap hardening applied without weakening assertions |
| `Phase2UITests` | 7 | Passed (115.4 s) |
| `Phase3UITests` | 8 | Passed (292.8 s) |
| `Phase4UITests` | 6 | Passed (281.8 s) |
| `TransactionEditUITests` | 3 | Passed (80.2 s) |
| `PrivacyOfflineUITests` | 2 | Passed (69.1 s) |
| `Phase5UITests` | 6 | **Passed** (part of final combined run) |
| `AccessibilityAuditUITests` | 3 | **Passed** (part of final combined run) |
| `PerformanceUITests` | 6 | **Passed** (part of final combined run) |

**Final combined run:** `Phase5UITests` (6) + `AccessibilityAuditUITests` (3) + `PerformanceUITests` (6) = **15 tests, 15 passed, 0 failed** (`build/ci-results/final-ui-phase5-a11y-perf.xcresult`, result `Passed`). `LegacyFlowUITests` = **14/14 passed** on final full-class rerun (`build/ci-results/final-legacy2.xcresult`). `Scripts/ci.sh ui-smoke` = **7 tests, 0 failures** (216.955 s). Total across all UI classes: **55 tests, 0 failures** in their final runs (by class on the final test build).

## Performance measurements

Environment: iPhone 17 Simulator, iOS 27.3 (Xcode 27.3). **No physical-device measurements were possible** (paired iPhones unavailable); simulator results do not satisfy the physical-device PRD gate.

### Repository-level benchmarks (`TralletTests/PerformanceTests`, in-memory 0/100/1,000-tx datasets with notes/categories/dates/synthetic PNG attachments every 25 rows)

| Metric | Simulator result | PRD target |
|---|---|---|
| Normal transaction save (1,000-tx context) | avg ~2 ms (3.15 / 2.37 / 1.91 ms); median assertion < 500 ms passed | <= 500 ms excluding media/network |
| History read + combined filter (1,000 tx) | avg ~7.3 ms (6.17 / 8.11 / 7.58 ms) | responsive scrolling/filtering |
| Ledger aggregation + spending report | avg ~3.8 ms (3.84 / 3.79 / 3.77 ms) | exact/fast |
| CSV export build | avg ~12 ms (12.85 / 11.28 / 11.94 ms) | exact/offline |
| Peak memory during repository benchmarks | ~64–66 MB | bounded |
| 0/100/1,000 dataset reconciliation | counts/totals match `LedgerCalculator`/report | no loss/duplicates |

### UI interaction and reliability (`TralletUITests/PerformanceUITests`)

| Metric | Simulator result (latest run) | Notes |
|---|---|---|
| Cold app launch (`XCTApplicationLaunchMetric`) | avg **0.905 s** (0.903 / 0.922 / 0.890) | <= 2 s target; simulator only |
| Launch-to-usable list clock metric | avg 3.808 s (3.904 / 3.782 / 3.739) | Includes XCUITest automation handshake; informational |
| 1,000-row scroll metric (3 swipes) | clock avg 48.6 s; memory peak avg 48.3 MB (49.8 / 47.6 / 47.5); physical memory delta negative (~-0.9 MB) | XCUITest snapshot-based swipes are slow; memory bounded with no growth; responsiveness verified by scroll completing without hang |
| End-to-end form + save interaction | avg 16.07 s (16.07 / 15.86 / 16.27) | Includes XCUITest navigation/typing/picker automation, not the in-app save commit (repository save ~2 ms) |
| Rapid double-tap Save | Exactly one row created; survives relaunch | Passed |
| Background/foreground + 2 terminate/relaunch | 4 rows preserved each time | Passed |
| Physical device | **Not measured** (devices offline) | See exact procedure in `Reports/PHASE5_MANUAL_CHECKLIST.md` |

No performance optimizations (caching/asynchrony) were introduced because simulator measurements showed no bottleneck; correctness/atomic-write paths remain unchanged.

## Accessibility verification matrix

| Area | Status | Evidence |
|---|---|---|
| Dynamic Type (UIKit storyboard/XIB labels, fields, buttons) | Fixed in S020 | Fixed fonts converted to `UICTFontTextStyle*` + `adjustsFontForContentSizeCategory`; decorative glyphs opted out; `UICTFontTextStyleTitle0`; ibtool warnings gone; `WalletCell` `AppTypography`; AX XXXL capture test passes |
| Dynamic Type (SwiftUI screens) | Verified at AX XXXL via capture/flows; automated `.dynamicType` audit excluded | SwiftUI Button/toolbar/Form wrappers produced OS-level "partially unsupported" false positives despite semantic fonts; AX XXXL capture test completes wallet/detail/filter/budget/profile/privacy flows |
| Largest AX size layout | **Issue M5-7** | `WalletStatusCell` summary labels truncate (`USD 1…`, `… 565.00`) at AX XXXL in `ax-xl_Phase5_WalletDetail.png`; Medium, pending |
| VoiceOver labels/values/reading order/chart summary | Implemented + automated descriptions pass; physical device traversal pending | `.sufficientElementDescription` audit passes; tables/inputs labeled; manual checklist pending |
| Minimum 44 pt touch targets | Verified on primary screens | `.hitRegion` audit passes (filter 44pt overlay, nav/tab/forms/alerts); manual checklist pending |
| Contrast (light/dark) | Fixed and audited on wallet flow/Insights/modals; Profile stack scoped for glass tab bar overlay | D5-7 fixes; rendered section header measured 5.8:1; light/dark/Increase Contrast screenshots captured; manual device contrast check pending |
| Increase Contrast / Reduce Motion | Simulator Increase Contrast capture passed; Reduce Motion manual pending | `Reports/screenshots/phase5/increase-contrast_*`; manual checklist |
| iPad + landscape | Captured and verified (iPad Pro 11-inch M5) | `ipad_Phase5_*` and `ipad_Phase5_Landscape_*`; search-bar collapse/filter coordinate handled; bottom inset on Profile |
| Status indicators not color-only, keyboard dismissal, safe areas | Existing + S020 fixes | Text + icons; manual location alert keyboard test; Profile bottom safe area; manual checks pending |
| Outstanding manual matrix | Pending | `Reports/PHASE5_MANUAL_CHECKLIST.md` |

## Localization coverage

- **Baseline:** English (`sourceLanguage: en`), bundled String Catalog compiled to `en.lproj/Localizable.strings`; catalog auto-synced to **272 keys** (English keys + comments); `InfoPlist.xcstrings` (camera/location usage descriptions) compiled to `en.lproj/InfoPlist.strings`; `Main.storyboard` English localized via `en.lproj/Main.strings` (generated with `ibtool`, registered as an `en` variant); `TransactionHistoryCell.xib` strings inventory saved under `Reports/PHASE5_STORYBOARD_STRINGS/` (runtime values are set from localized code; header/footer/annotation XIBs contain no user-facing runtime text).
- **UIKit extraction:** ~200 user-facing literals in controllers/cells/DesignSystem/Domain/Services wrapped with `NSLocalizedString` (alerts, titles, buttons, placeholders, validation, empty states, accessibility labels/hints). Persisted values (category names, payment method `Cash`/`Credit Card`, transaction type raw values, CSV columns, enum/entity identifiers) were not altered; display helpers map known legacy persisted values to localized labels.
- **Privacy disclosure alignment:** removed `NSPhotoLibraryUsageDescription` (receipts use `PHPicker`, no photo-library authorization; no `PHPhotoLibrary` call); camera and when-in-use location descriptions remain and are localized via `InfoPlist.xcstrings`.
- **Locale verification:** `LocalizationTests` checks `MoneyFormatter`/`Money.parse` for en_US, en_SG, id_ID, ja_JP, and 3-decimal KWD / 0-decimal JPY; CSV invariant formatting untouched (existing tests).
- **Indonesian readiness:** 171 entries already carried `machine_translated` Indonesian values in the pre-existing `7af0891` catalog; English remains complete baseline. **M5-6:** these unreviewed translations must be reviewed or removed before shipping Indonesian. No new translations were added by S020.
- **Xcode sync note:** the catalog is updated during the first build after adding a key and compiled on the next build; `LocalizationTests` guards source-key completeness against the catalog so CI catches missing syncs (built test bundle verified).

## Privacy and security audit

- **Privacy manifest (`PrivacyInfo.xcprivacy`):** `NSPrivacyTracking = false`; empty tracking domains/collected data; required-reason APIs: `NSPrivacyAccessedAPICategoryUserDefaults` `CA92.1` (app-owned settings in `SettingsService`) and `NSPrivacyAccessedAPICategoryFileTimestamp` `C617.1` (`ExportFileStore` reads staging file modification dates for stale cleanup). Source audit found no other required-reason APIs (no disk-space, boot-time, or active-keyboard usage). `plutil -lint` OK; bundled manifest validated by test.
- **Info.plist / permissions:** camera (`NSCameraUsageDescription`), location when-in-use (`NSLocationWhenInUseUsageDescription`), no ATS exceptions, `CFBundleDevelopmentRegion=en`, launch screen BackgroundColor only. Photo picker requires no permission; unused photo key removed. Permissions requested only on relevant actions; manual entry works when denied (automated denied-location test passes).
- **Storage/exports:** unchanged from Phase 1/4 protections (Core Data/file protection, migration backups, protected attachment storage, CSV staging with `0600`/cleanup, shared-file preservation on reset); verified by existing tests + `PrivacyAndOfflineTests`.
- **Logging/network:** source scan found no `URLSession`/`URLRequest`/HTTP endpoints, no API keys/credentials, no ATS exceptions; legacy FX network call remains absent; no credential value printed or history rewritten.
- **Maintainer actions:** previously exposed FX credential still requires rotation/revocation (A5-1, cannot be done locally); `armv7` in `UIRequiredDeviceCapabilities` unchanged pending approval (recommend removal: obsolete 32-bit capability on an iOS 18-only app); `DEVELOPMENT_TEAM` preserved (not a secret; needed for device/TestFlight) pending confirmation (M5-5).

## Offline and permission-denied verification

- **Automated (simulator):** `PrivacyOfflineUITests.testDeniedLocationPermissionStillAllowsManualLocationAndExpenseSave` (resets/denies location prompt via springboard, opens Select Location, returns, enters manual location "Harbor Station", saves USD 20 expense, verifies history row) and `testManualWalletAndBudgetFlowsWorkWithoutNetwork`; `PrivacyAndOfflineTests` cover manual FX snapshot, entry, budget, report, CSV and owned defaults with no network services. Source audit confirms no network path; app remains functional offline by design.
- **Manual airplane mode (physical device):** **not performed** (devices offline). Steps are in `Reports/PHASE5_MANUAL_CHECKLIST.md`; core flows listed there match the automated coverage.
- **Distinction:** simulator tests use synthetic isolated stores and deny location via the system prompt; actual Airplane Mode / denied camera/photo/location on a physical device remains pending manual verification.

## Usability study materials and actual results

Prepared under `Reports/usability/`:

- `STUDY_PLAN.md`, `CONSENT_GUIDANCE.md`, `TASK_SCRIPT.md` (8 synthetic Harbor Trip tasks), `OBSERVATION_CHECKLIST.md`, `RESULTS_TEMPLATE.md` (explicitly NOT COLLECTED), `SESSION_LOG.csv` (empty header template), `INTERNAL_WALKTHROUGH.md`.
- `Scripts/usability_summary.py` computes per-task completion rates with denominators, median basic expense-entry time, and PRD pass/fail; prints NOT COLLECTED and exits non-zero for an empty log. Verified on empty `SESSION_LOG.csv` (prints NOT COLLECTED; no fabricated data).
- **Actual participant results:** none collected in S020. T5.5 remains unchecked. Internal walkthrough defects are recorded in `Reports/PHASE5_DEFECT_LOG.md`.

## Defects discovered and resolved in S020

Full reproduction/root-cause/fix/regression entries in `Reports/PHASE5_DEFECT_LOG.md` (D5-5–D5-11 added this session):

- **D5-5 (High, fixed local):** Remote CI setup failure (~1 s) caused by early-exit `awk` pipeline under `set -o pipefail` in `select_xcode`, plus no setup log artifact. Fixed with pure-bash parsing, `|| true` probes, exact Xcode pin, `$GITHUB_ENV` sharing and step-level logs. Remote rerun pending push.
- **D5-6 (High, fixed):** Legacy UIKit screens lacked Dynamic Type (fixed fonts, missing `adjustsFontForContentSizeCategory`, decorative glyph warning, invalid IB large-title style name). Fixed across storyboard/XIB/code; AX XXXL capture passes; ibtool warnings gone.
- **D5-7 (High, fixed):** Contrast failures (orange payment text, system-red reset, disabled Save Budget, default grey Form headers/footers/helpers, system glass toolbar Cancel). Fixed with semantic color tokens, accessible disabled button style, `FormSectionHeader`, styled footers and high-contrast plain toolbar labels. Audits pass.
- **D5-8 (High, fixed):** Missing accessibility descriptions for wallet list/form table views and amount/notes text fields. Labels added; audits pass.
- **D5-9 (Medium, addressed):** iPad findings: search bar collapses to Search button (filter reachable, test updated), filter sheet dismisses from presenting controller, XCUITest coordinate workaround for iPad form-sheet Cancel frame offset, Profile safe-area bottom inset, toolbar label truncation fixed with `fixedSize`.
- **D5-10 (Medium, fixed):** Unused `NSPhotoLibraryUsageDescription` mismatch with PHPicker behavior removed; `InfoPlist.xcstrings` added; tests updated.
- **D5-11 (Low, test-only):** Credit-card limit field hidden under keyboard in legacy UI test after font changes; test scrolls keyboard-aware; assertions unchanged.

**Open items (documented, not resolved):**

- **M5-7 (Medium):** `WalletStatusCell` horizontal summaries truncate at AX XXXL (`USD 1…`, `… 565.00`). Needs a responsive layout pass (wrap/stack summary columns at accessibility sizes) — verified via `Reports/screenshots/phase5/ax-xl_Phase5_WalletDetail.png`.
- **M5-6 (Medium):** 171 pre-existing `machine_translated` Indonesian entries need review/removal before release.
- **M5-1:** Analysis tab still commented out; two-tab navigation preserved; maintainer choice between two-tab doc alignment (recommended, smallest scope) or restoring three tabs.
- **M5-3:** Physical-device and manual accessibility/airplane-mode verification (including Reduce Motion, VoiceOver traversal, device contrast) pending.
- **M5-4:** Residual warnings: legacy Core Data transformable attributes/v1 missing inverse (require model migration — out of scope), AppIntents notice; storyboard Dynamic Type warning fixed.
- **M5-5:** `DEVELOPMENT_TEAM` preserved pending confirmation.
- **A5-1:** FX credential rotation/revocation pending maintainer.

No critical defects remain; M5-7 is Medium with a workaround (reduce text size) and blocks T5.4 only together with manual checks.

## Remaining limitations and maintainer actions

1. **Commit/push S020 changes** (or open PR) so CI runs on the fixed workflow; confirm green run, artifacts and record URL/SHA/Xcode 26.6/simulator. Ensure `gh auth login` if agent should inspect logs/artifacts. (T5.1)
2. **Physical device** (connect/unlock/trust iPhone; devices were offline): run `PerformanceUITests` on device (isolated store; do not reset real data), capture Instruments memory/leaks trace on 1,000-row seed, record model/iOS/Xcode/SHA/measurements in `Reports/PHASE5_MANUAL_CHECKLIST.md`/report. (T5.3)
3. **Manual accessibility/offline checklist** on device: VoiceOver traversal, largest Dynamic Type, light/dark/Increase Contrast, Reduce Motion, airplane mode, denied camera/photo/location. Decide on M5-7 fix. (T5.4)
4. **Localization review:** review/remove 171 machine-translated Indonesian entries (M5-6) before shipping Indonesian; catalog English baseline is complete.
5. **Credential rotation** (A5-1); approve `armv7` removal and confirm `DEVELOPMENT_TEAM` keep/remove (M5-5); choose Analysis-tab option (M5-1).
6. **Usability study:** recruit ≥5 consenting participants, use `TASK_SCRIPT.md`/`CONSENT_GUIDANCE.md`, fill `SESSION_LOG.csv`, run `Scripts/usability_summary.py`, complete `RESULTS_TEMPLATE.md`, triage defects. (T5.5)
7. Resolve M5-4 legacy warnings only if a model migration is approved for Phase 6.

## Phase 6 readiness assessment

Independent Phase 5 engineering is complete and revalidated: reproducible CI locally, 282 unit/integration + 55 UI tests, simulator performance/stress coverage, full UIKit localization extraction, privacy manifest/disclosure alignment, offline/denied-permission automation and accessibility audits/fixes with screenshot evidence. **Phase 6 should not start** until T5.1 remote CI is green on the new commit, T5.3 physical-device performance + T5.4 manual/device accessibility/airplane-mode checks are recorded, M5-7/M5-6/credential rotation/armv7 decision are closed or explicitly accepted, and T5.5 participant results meet the PRD criteria (or are explicitly accepted by the maintainer). Do not mark T5.1/T5.3/T5.4/T5.5 complete without that evidence.

## Artifacts

- Reports: `Reports/PHASE5_REPORT.md`, `Reports/PHASE5_DEFECT_LOG.md`, `Reports/CI_REPRODUCIBILITY.md`, `Reports/PHASE5_MANUAL_CHECKLIST.md`, `Reports/PHASE5_VERIFICATION_LOG.md`, `Reports/usability/*`, `Reports/PHASE5_STORYBOARD_STRINGS/*`, `Reports/screenshots/phase5/{light,dark,ax-xl,increase-contrast,ipad}_Phase5_*.png` (plus earlier `Phase5_*.png`).
- Source/config highlights: `.github/workflows/ci.yml`, `Scripts/ci.sh`, `Scripts/usability_summary.py`, `Trallet/Supporting Files/{Localizable.xcstrings,InfoPlist.xcstrings,Info.plist,AppDelegate.swift}`, `Trallet/Views/en.lproj/Main.strings`, `Trallet/Views/Base.lproj/Main.storyboard`, localized controllers/cells/features, `TralletTests/{LocalizationTests,PrivacyAndOfflineTests,PerformanceTests,DesignSystemTests}.swift`, `TralletUITests/{Phase5UITests,AccessibilityAuditUITests,PrivacyOfflineUITests,PerformanceUITests,LegacyFlowUITests,Phase2UITests}.swift`, `Trallet.xcodeproj/project.pbxproj`.
- Documentation: `TASKS.md`, `PHASES.md`, `ARCHITECTURE.md` (§16–§17), `DESIGN.md` (§13), `MEMORY.md` (S020).
