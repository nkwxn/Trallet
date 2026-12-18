# Phase 5 Report — Quality Hardening (Completion Session S020)

Date: 2026-12-17
Starting commit for S020: `7af0891` ("Commit for Phase 5 Progress", `main` = `origin/main`)
Working tree: S020 changes are **uncommitted** (no commit, push, merge or signing change was made).
Primary environment: Xcode 27.3 (27C47), macOS 27.3, iPhone 17 simulator (iOS 27.3, UDID `CA7C63A6-172A-4F15-A26D-4D131798A40D`); secondary iPad Pro 11-inch (M5) simulator (`B32A5367-B407-430E-870A-FA419E5F7199`).
Status: **T5.2 complete; T5.1, T5.3, T5.4, T5.5 implemented as far as engineering can go but unchecked pending maintainer/human gates** (remote CI on the new commit, physical-device performance/accessibility/airplane-mode checks, manual accessibility review, participant sessions, credential rotation and product decisions). See "Task status" for exact missing evidence.

## T5.6 | Foldable compatibility addendum, 2026-12-18

Scope added after S020. Follow `Reports/PHASE5_MANUAL_CHECKLIST.md`. For each run, record commit and local changes, build, Xcode, SDK, runtime, destination, date, command or manual steps, and evidence path. Use one row per configuration. Use Pass, Fail, Blocked or Not run.

### Environment and build (T5.6a)

- Branch: `main`; HEAD `91a4bb5`; all work below is uncommitted and no commit/push/publication occurred.
- Xcode: `Xcode 27.3 (27C47)`, `iPhoneOS27.3.sdk` / `iPhoneSimulator27.3.sdk` (meets the iOS 27.1 SDK minimum). Deployment target remains iOS 18.0; signing unchanged (`CODE_SIGNING_ALLOWED=NO` for simulator builds).
- Simulator: `iPhone Duo` runtime `iOS 27.3 (24C64)`, destination ID `76EA14D3-F4B9-4266-9948-B92D648F1F5C` (the other listed Duo, `979F6F7A-...`, was not used). Standard regression simulators: iPhone 17 (`CA7C63A6-172A-4F15-A26D-4D131798A40D`, iOS 27.3) and iPad Pro 11-inch (M5) (`B32A5367-B407-430E-870A-FA419E5F7199`, iOS 27.3).
- Build command: `xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=76EA14D3-F4B9-4266-9948-B92D648F1F5C' -derivedDataPath build/DerivedData-duo CODE_SIGNING_ALLOWED=NO build` — **BUILD SUCCEEDED** (`build/duo-baseline-build.log`). UI test builds also succeeded after the fixes.
- Commands and logs: `build/duo-*.log`, result bundles `build/duo-*.xcresult`, `build/iphone17-regression.xcresult`, `build/ipad-regression.xcresult`.
- Apple references reviewed 2026-12-18: Prepare for iPhone Duo, Preparing your app for iPhone Duo, Designing for iPhone Duo HIG, App Store Connect screenshot specifications. Apple lists the Duo screenshot requirement from **April 2027** for builds using iOS 27.1 SDK or later; T6.2 must recheck current guidance and recapture changed release screens. The four captures below are QA targets only.

### Results by check

| Check | Display, pose, orientation | Language, appearance, text | Result | Evidence or blocker |
| --- | --- | --- | --- | --- |
| T5.6a Baseline | Duo outer/inner, iOS 27.3 | n/a | Pass | Xcode 27.3, SDK 27.3, Duo ID above; build + tests built; `build/duo-baseline-build.log` |
| T5.6b Folding, partial folds, rotations | Outer closed 0 rad, inner open π, partial 0.6/1.2/2.2 outer and 2.2/1.6/0.8 inner; 3 orientations on inner; fold outer↔inner while Wallet Detail open | Light, default, English | Pass | `testHingePosesDisplaysAndRotationsKeepLayoutUsable` passed (64.3 s); navigation/balance preserved; Add button inside window and hittable; `FoldableCompatibilityUITests` |
| T5.6b Inner Split View / Device Hub poses | Inner Split View widths left/right; tent/book/laptop poses in Device Hub | n/a | Not run | No reliable XCUITest automation for Split View width resizing or Device Hub pose controls; exact manual steps in `Reports/PHASE5_MANUAL_CHECKLIST.md`; T5.6b and T5.6 remain open |
| T5.6c Ledger continuity | Inner→outer→inner edit with keyboard visible; outer→inner→outer reverse edit and cancel; relaunch | Light, default, English | Pass | `testEditAcrossFoldPreservesDraftReceiptTotalsSaveCancelAndRelaunch` passed (226.8 s); `testDraftsSelectionSearchFiltersSortingAndScrollSurviveResizing` passed (132.3 s). Totals 525/125/275 → 520/130/270; four entries; single save; receipt/draft/focus preserved; immediate updates on Transaction Detail, Wallet Detail, list, Budget, Insights; cancel and relaunch keep 80 |
| T5.6d Usability/accessibility (automated/visual) | Outer + inner; archive/restore, receipt grid, export popover, Profile About last row; audits on both displays | English + Indonesian, light + dark, default + AX XXXL (8 configurations per display) | Pass | `testWalletOptionsArchiveRestoreReceiptGridExportAndProfileAcrossDisplays` passed (171.6 s); `testLocalizationAppearanceAndTextSizeOnBothDisplays` passed (354.1 s); `testAccessibilityAuditOnOuterAndInnerDisplays` passed (24.6 s); M5-7 outer test passed (15.5 s); `Phase4UITests.testInsightsSupportsLargestAccessibilityTextSize` passed (30.3 s). |
| T5.6d Export-share resize and manual VoiceOver | Outer + inner share popover resized while open; VoiceOver reading order | Light, English | Not run | Resize/unfold while export share popover is open and manual VoiceOver traversal are listed as exact manual steps in `Reports/PHASE5_MANUAL_CHECKLIST.md`; T5.6d and parent T5.6 remain open. |
| T5.6e Captures | Outer portrait 1398×2034; inner portrait 2007×2853 | English + Indonesian, light, default | Pass | Four native PNGs verified below; raw captures in `Reports/screenshots/phase5/iphone-duo/qa/raw/`; candidate files in `outer/` and `inner/` |
| T5.6f Regression/evidence | Duo + standard iPhone 17 + iPad Pro 11-inch | Multiple | Pass | Duo: 286 unit tests, 0 failures; Duo UI suite (6 Foldable tests + M5-7/audit/Insights AX regressions) passed; iPhone 17: 9 targeted UI tests passed; iPad Pro 11-inch: 9 targeted UI tests passed. Details below. |

### T5.6c fixture and observed values

The synthetic fixture (`-uitest-seed-duo`) uses an isolated store/defaults per run: USD wallet “Duo Trip”, opening 500.00, top-up 100.00, cash expense 75.00 with synthetic receipt, card expense 50.00, budget 400.00.

| Step | Cash balance | Total spent (Insights) | Budget left | Ledger entries incl. opening |
| --- | ---: | ---: | ---: | ---: |
| Initial | 525.00 | 125.00 | 275.00 | 4 |
| Save cash expense 75 → 80 | 520.00 | 130.00 | 270.00 | 4 |
| Edit 80 → 90 and cancel | 520.00 | 130.00 | 270.00 | 4 |
| Relaunch after cancellation | 520.00 | 130.00 | 270.00 | 4 |

- Wallet Detail showed Wallet Status cash Total Expense 75.00 → 80.00 and Budget Spent 125.00 → 130.00; wallet list showed 525.00 → 520.00; Insights showed total 125.00 → 130.00, cash 75.00 → 80.00, card 50.00 unchanged; Transaction Detail showed 75.00 → 80.00. No pull-to-refresh or relaunch was required before verification. Save was tapped once; Update Transaction was not left presented and the ledger stayed at four records.
- The edit test began on inner, folded to outer while the keyboard was visible and unfolded back; draft “80”, category/payment method, keyboard focus and the synthetic receipt thumbnail were preserved. The reverse edit began on outer, folded inner→outer, cancelled with Discard, and kept 80.00 and the receipt. Duplicate-save protection remained covered by existing `Phase2UITests`/`Phase4UITests`.
- New-transaction and Budget drafts, category and payment-method selection, search text/results, Cash filter apply, Oldest-first sort and history visibility survived folds. Popover-anchored Location and Payment Method pickers presented on inner regular width.

### T5.6d matrix and retests

- The matrix test launched eight configurations (English/Indonesian × light/dark × default/AX XXXL) and verified Wallets title, Wallet Detail balance label, options menu and Insights/chart on both outer and inner displays. Indonesian labels included `Dompet Perjalanan Saya`, `Saldo`, `Wawasan`, and localized currency formatting (`USD 525,00`).
- M5-7 retest: at AX XXXL on outer 1398×2034 the balance now wraps as `USD` / `525.00` with no ellipsis (`Duo_outer_M5_7_AX_XXXL` attachment in `build/duo-final-ax-audit.xcresult`); `AccessibilityAuditUITests.testLargestAccessibilityTextWalletSummaryDoesNotTruncate` passed on Duo outer, iPhone 17 and iPad Pro 11-inch.
- Wallet options Archive/Restore changed the title to `Duo Trip (Archived)` and back on both displays. Export confirmation cancel left the wallet unchanged. Export share presentation on inner was dismissed and cleaned up; on outer it was a popover anchored within the window and was dismissed with the popover dismiss region. Profile’s final About row and Appearance row met 44 pt (43.5 pt tolerance) and were reachable on both displays. Custom filter button measured 44×44 pt; system tab bar buttons are 44×58 pt. Automated accessibility audits (`hitRegion`, `sufficientElementDescription`) passed on Wallets, Wallet Detail and Insights on both displays; manual VoiceOver reading-order traversal remains a T5.4 physical-device checklist item.
- Fixed during T5.6: receipt grid adaptation and edit-form receipt display (D5-17), reused `WalletStatusCell` totals reset (D5-18), M5-7 AX wrap on Duo outer (D5-19), payment-method popover anchor (D5-20), Indonesian Insights dated-summary caption (D5-21).

### T5.6e screenshot candidates

All four were captured at native size from the selected Duo simulator (`simctl io screenshot`), then converted losslessly from BGRA to 8-bit RGB (no resizing, no crop) to remove the alpha channel. Synthetic fixture only; no debug overlays, keyboard, simulator frame or personal data. Raw diagnostics remain separate under `Reports/screenshots/phase5/iphone-duo/qa/raw/`.

| File | Display, locale, screen, orientation | `sips` | `hasAlpha` / samples | Visual review |
| --- | --- | --- | --- | --- |
| `Reports/screenshots/phase5/iphone-duo/outer/en-wallet-detail-portrait.png` | Outer, English, Wallet Detail, portrait | 1398×2034 | no / 3 | Wallet Status balance/income/expense, budget card and Add button clear; synthetic Duo Trip |
| `Reports/screenshots/phase5/iphone-duo/outer/id-wallet-detail-portrait.png` | Outer, Indonesian, Wallet Detail, portrait | 1398×2034 | no / 3 | `Saldo`, `Status Dompet`, `Anggaran Perjalanan`, `USD 525,00` clear |
| `Reports/screenshots/phase5/iphone-duo/inner/en-insights-portrait.png` | Inner, English, Insights, portrait | 2007×2853 | no / 3 | Summary, categories, chart labels `USD 75/50/25/0` and localized date summary clear |
| `Reports/screenshots/phase5/iphone-duo/inner/id-insights-portrait.png` | Inner, Indonesian, Insights, portrait | 2007×2853 | no / 3 | `Wawasan`, `USD 125,00`, chart and Indonesian dated summary clear |

### T5.6f regression evidence

- `TralletTests` on Duo: **286 tests, 0 failures** (includes new `FoldableCompatibilityTests` verifying the Duo fixture totals, four ledger entries including opening, single update and attachment preservation). Log: `build/duo-unit.log`; result: `build/duo-unit.xcresult`.
- New Duo UI coverage in `TralletUITests/FoldableCompatibilityUITests.swift`: pose/rotation, ledger edit/save/cancel/relaunch, drafts/search/filter/sort, options/receipt/export/Profile, language/appearance/AX matrix, M5-7 outer, both-display accessibility audit, and a capture-driver test skipped unless `DUO_CAPTURE=1`. Passing results recorded above; final combined run `build/duo-final-poses-ledger.log` (testEdit 226.8 s + testHinge 64.3 s), `build/duo-t56c-drafts.log`, `build/duo-t56d-options.log`, `build/duo-t56d-matrix.log`, `build/duo-final-ax-audit.log`. `Scripts/capture_duo_screenshots.sh` + `build/duo-capture.log` captured the four candidates.
- Standard iPhone 17 (iOS 27.3) targeted regressions: **9 tests, 0 failures** (Phase5 accessibility audit; Phase4 Insights acceptance, CSV export, Insights AX; TransactionEdit 3; M5-7 AX; Phase2 Archive/Restore). Log `build/iphone17-regression.log`, result `build/iphone17-regression.xcresult`.
- Standard iPad Pro 11-inch (M5, iOS 27.3) targeted regressions: **9 tests, 0 failures** (same set). Log `build/ipad-regression.log`, result `build/ipad-regression.xcresult`.
- Not run / outstanding: Device Hub tent/book/laptop pose names and inner Split View width resizing on both sides; export share-sheet resize while the share popover is open; manual VoiceOver traversal (exact steps in `Reports/PHASE5_MANUAL_CHECKLIST.md`). `T5.6b`, `T5.6d` and the parent `T5.6` remain open. No critical or high defects remain open in the automated scope.

Preserve the S020 results below as historical evidence.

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


## S021 | Physical-device verification, localization and T5.5 tooling (2026-12-18)

Starting point: `91a4bb5` ("Move Archive button into a groupped menu") with S021 changes uncommitted. Toolchain: Xcode 27.3 (27C47), macOS 27.3. T5.1 (CI #2 green on `08501d9`) and T5.2 (55-test local regression) evidence preserved; T5.6 work in the shared workspace was not modified except where the profile layout fix benefits it.

### Status after S021

| Task | Status | Evidence / remaining gate |
|---|---|---|
| T5.1 | Complete (unchanged) | CI #2 green 2026-12-18 on `08501d9`; artifact `xcresults-1` expires 2027-01-01 00:46 UTC. Full run URL and verification scope in `TASKS.md`. |
| T5.2 | Complete (unchanged) | 55-test local UI regression; S021 added `LocalizationJourneyUITests` (2), `PerformanceUITests` signpost/launch tests (2) and expanded `AccessibilityAuditUITests` (1) — see simulator regression log at end. |
| T5.3 | **Unchecked** | Physical iPhone 12 + iPhone 11 passed all 8 `PerformanceUITests`: launch/launch-to-list/save pass; scroll/memory bounded; rapid/relaunch pass. Still missing: Instruments Allocations/Leaks trace during repeated receipt viewing; device-side 1,000-row search/filter UI timing. |
| T5.4 | **Unchecked** | English + Indonesian journeys pass on devices (iPhone 12 English; iPhone 11 Indonesian with ID-region comma formatting; iPhone 12 Indonesian with its own dot region formatting — both languages same device). M5-6 resolved (276 keys en+id translated/validated; Indonesian storyboard/InfoPlist; 16/16 usability fixtures); M5-7 fixed and verified at AX XXXL on both iPhones; iOS 18 About-row regression fixed; denied-location + offline + accessibility audits pass on iPhone 12. Still missing human/device checks: VoiceOver traversal, Reduce Motion, Increase Contrast, device text size/rotation, Airplane Mode, denied camera/photo, device Reset with isolated store; credential rotation (A5-1) remains owner action. |
| T5.5 | **Unchecked** | Scoring script fixed and regression-tested with 16 synthetic fixtures (duplicates, missing core tasks, assisted/aborted, data-loss/arithmetic flags, 1/1 NOT VERIFIED, 90% boundary, exclusions, NOT COLLECTED). Moderator handoff ready; no participants recruited or results collected. |

### Physical devices and data-safety preflight

- iPhone 12 (iPhone 13,2, iOS 27.2.1, dark appearance, text Large, Increase Contrast/Reduce Motion/VoiceOver off) and iPhone 11 (iPhone 12,1, iOS 18.7.8, light appearance, VoiceOver off) connected, Developer Mode enabled, run serially. Device identifiers omitted.
- Trallet 0.1.0 (5) was already installed on both as a developer-signed build (`builtByDeveloper=true`); no uninstall/reset occurred. Tests installed the debug test build in place and every test launch used `-uitest-store-path` (mapped to the app's own temporary directory in S021) plus an isolated defaults suite; the default store was never opened by tests.

### T5.3 device measurements (Debug build, same 1,000-tx fixture)

| Metric (target) | iPhone 12 iOS 27.2.1 | iPhone 11 iOS 18.7.8 |
|---|---:|---:|
| `XCTApplicationLaunchMetric` avg (≤ 2 s) | **0.594 s** (0.751/0.519/0.514) | **0.248 s** (0.252/0.246/0.247) |
| Launch→usable wallet list signpost avg (≤ 2 s) | **1.154 s** (1.149/1.146/1.166) | **1.095 s** (1.090/1.091/1.103) |
| Save tap→committed+refreshed wallet signpost avg (≤ 500 ms, excludes sheet animation) | **7.8 ms** (8.7/8.1/7.9/7.3/7.1) | **9.9 ms** (9.7/9.1/10.1/10.4/10.0) |
| 1,000-row scroll, 3 automated swipes clock avg | 10.236 s (XCUITest gesture overhead) | 9.315 s |
| 1,000-row scroll peak memory avg / delta | **22.03 MB** / −54.6 kB | **22.52 MB** / −16.4 kB |
| Rapid double-tap Save | one row, persists after relaunch | same |
| Background/foreground + 2 terminate/relaunch | 4 rows preserved | 4 rows preserved |
| Driver performance fixes | Cached grouped sections once per query/data change (no re-aggregation per table callback); `estimatedRowHeight = 96` lazy row heights. `viewDidAppear` on simulator dropped 6.08 s → 0.58 s; `refreshSections` 0.003 s for 1,001 rows. | Same build; scrolling test passes. |

Evidence bundles (local, retained under `build/ci-results/device/`): `iphone12-perf-final-20261218-1310.xcresult`, `iphone11-perf-final-20261218-1336.xcresult`. iPhone 11 first attempt failed test-runner initialization ("Timed out while enabling automation mode"); immediate retry passed (transient). **NOT RUN:** Instruments Allocations/Leaks trace with repeated receipt viewing; device search/filter UI timing; exact next steps are in the manual checklist.

### T5.4 localization, accessibility, privacy and offline

- **Indonesian catalog:** reviewed/completed `Localizable.xcstrings` to 276 keys, every key has `en` and `id` values in `translated` state; format-specifier parity enforced; removed `machine_translated` states; added missing Preferences/Uncategorized/format strings; localized Insights undated/count fragments. `InfoPlist.xcstrings` id camera/location strings marked translated. Added `Trallet/Views/id.lproj/Main.strings` (registered in project; compiled into bundle). Legacy wallet amount/FX inputs now parse locale-aware (`Money.parse(locale: .current)` / locale `Decimal`), fixing Indonesian decimal comma input.
- **Device locale journeys:** `LocalizationJourneyUITests` (isolated store) passed:
  - iPhone 12 English: `iphone12-l10n-20261218-1352.xcresult` (English passed; initial Indonesian attempt failed only on the test's hard-coded comma expectation because physical iOS keeps device Region separate from the app language override).
  - iPhone 11 Indonesian: `iphone11-l10n-clean-20261218-1610.xcresult` — **PASS** (458.8 s), asserting `USD 500,00`, `USD 46,88`, `IDR 500.000,00`.
  - iPhone 12 Indonesian (same-device both-language check): `iphone12-l10n-id-20261218-1625.xcresult` — **PASS** (409.2 s) with device-region dot formatting (`USD 500.00`, `IDR 500,000.00`).
  - Covers: empty state; USD wallet creation; manual-FX overseas wallet; cash/card add/edit/delete; top-up; manual place entry; receipt source sheet; invalid-amount/discard alerts; search; filters; budget; Insights; CSV export alert/share sheet; Profile/About/Privacy; default-currency row. Persisted category names remain stored English values by design.
- **Accessibility:** M5-7 fixed (`WalletStatusCell` wrapping, vertical AX stack, dynamic heights, strong constraint outlets); `AccessibilityAuditUITests.testLargestAccessibilityTextWalletSummaryDoesNotTruncate` passes on simulator, iPhone 12 (16.35 s) and iPhone 11 (16.46 s); screenshots `Reports/screenshots/phase5/device/iphone{12,11}-ax_M5_7_WalletSummary.png`. Device privacy + audit run on iPhone 12: `iphone12-privacy-a11y-20261218-1645.xcresult` 5/6 passed (only the M5-7 label expectation failed; fixed and retested). Found/fixed a real iOS 18 regression: unconditional bottom `safeAreaInset` shifted Profile About row accessibility frame so taps missed; now inset only on iOS 26+; `Phase3UITests/testAboutAndPrivacyScreens` passes on iPhone 11.
- **Offline/denied:** `PrivacyOfflineUITests` passed on iPhone 12 (denied location prompt → manual place/save; offline budget). `PrivacyAndOfflineTests` unit suite covers manifest reasons, no ATS/network/credentials, offline manual FX/entry/budget/report/CSV. **NOT RUN (manual):** Airplane Mode, denied camera/photo + PHPicker selection, VoiceOver traversal, Reduce Motion, Increase Contrast, device text-size setting/rotation, device Reset All Data. Consolidated tap-by-tap steps added to `Reports/PHASE5_MANUAL_CHECKLIST.md`.
- **Privacy/security:** manifest/reasons revalidated; no network/credential references in source; credential rotation (A5-1) remains an owner action; `armv7`/`DEVELOPMENT_TEAM` unchanged pending approval.

### T5.5 scoring audit and study readiness

- `Scripts/usability_summary.py` rewritten to validate rows strictly: required columns, explicit yes/no booleans, integer assistance count, positive timings, duplicate participant/task rejection, unknown task rejection, eligibility/consent consistency; only explicit `eligible=yes` + `consent_recorded=yes` participants count; requires ≥5 distinct eligible participants with valid results for every core task before PASS; 1/1 is NOT VERIFIED; assisted/aborted/failed attempts stay in denominators; timings count only for completed-unassisted cash_expense without exclusion, every excluded timing is listed, missing/excluded successful timing marks timing NOT VERIFIED; arithmetic/data-loss flags FAIL and list rows; exit codes 0 PASS / 1 NOT COLLECTED / 2 validation error / 3 FAIL or NOT VERIFIED.
- Added `Scripts/test_usability_summary.py` — **16 synthetic fixture tests, all pass** (empty NOT COLLECTED; 1/1 NOT VERIFIED; 5/5 PASS with median 14.00 s; 90% boundary 9/10 PASS; duplicate rows; missing core task; assisted attempt 4/5 FAIL + excluded timing; data-loss/arithmetic fail; ineligible/unconsented excluded; explicit exclusion/missing time NOT VERIFIED; contradiction/unknown task/malformed boolean/inconsistent eligibility validation errors; optional offline probe). Added `Reports/usability/MODERATOR_HANDOFF.md`, updated `SESSION_LOG.csv` header, plan/checklist/results template with timing definition/exclusion rules. **No participant data collected; T5.5 remains open.**

### New defects fixed in S021

D5-12 1,000-row wallet main-thread stall (repeated aggregation + eager automatic row heights) — fixed/measured; D5-13 incomplete Indonesian localization/M5-6 + untranslated Insights fragments + POSIX-only wallet/FX parsing — fixed and device-verified; D5-14 iOS 18 Profile About row tap blocked by unconditional bottom safe-area inset — fixed; M5-7 truncation — fixed; D5-15 test-harness/isolation hardening (device store path, AX snapshot benchmark flag, iOS 18 alert dismissal, region expectation, share-sheet fallback); D5-16 Phase 2/Phase 3 archive tests updated for `91a4bb5` moving `WalletArchiveButton` into the wallet options menu (assertions preserved). Details in `Reports/PHASE5_DEFECT_LOG.md`. Reports/CI_REPRODUCIBILITY.md and earlier S020 sections still mention the superseded `macos-26`/Xcode 26.6 runner/pending state and remain documentation follow-ups (T5.1 evidence in TASKS.md is authoritative).

### Simulator regression on final S021 code

- Unit/integration: **285 tests, 0 failures** (`xcodebuild ... -only-testing:TralletTests`, Xcode 27.3, iPhone 17 simulator iOS 27.3).
- UI suite by class on final code: Legacy 14/14, Phase2 7/7 (after D5-16 archive menu test update), Phase3 8/8 (after D5-16), Phase4 6/6, TransactionEdit 3/3, PrivacyOffline 2/2, Phase5 6/6, AccessibilityAudit 4/4 (includes M5-7 AX test), Performance 8/8 (includes signpost tests), LocalizationJourney 2/2 — **0 failures** (see `Reports/PHASE5_VERIFICATION_LOG.md`). D5-16: two Phase2 archive tests and one Phase3 archived-budget test still looked for `WalletArchiveButton` directly in the nav bar after commit `91a4bb5` moved it into `WalletOptionsButton` menu; tests updated to open the options menu with all assertions preserved.
