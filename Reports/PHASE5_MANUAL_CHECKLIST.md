# Phase 5 Manual Verification Checklist (Device / Human-in-the-Loop)

For T5.3 and T5.4, use a named physical iPhone and iPad (or landscape iPad
simulator) with synthetic data only. Record model, iOS version, Xcode version
and build SHA in the report. Automated simulator evidence is recorded in
`Reports/PHASE5_REPORT.md` and must not be confused with these device checks.

T5.6 has its own simulator-only procedure below.

## Physical-device performance (T5.3)

Device: `iPhone ____ (iOS ____)` | Xcode: `____` | Commit: `____`

- [ ] Confirm whether a Trallet build with real data is installed. If yes, run
      only `PerformanceUITests` (isolated temporary stores); do not run the
      hosted unit performance tests against real data.
- [ ] Run from Xcode: scheme `Trallet`, destination device, Test
      `TralletUITests/PerformanceUITests` (or `xcodebuild ... -destination
      'platform=iOS,id=<UDID>' -only-testing:TralletUITests/PerformanceUITests
      -resultBundlePath build/ci-results/device-perf.xcresult test`).
- [ ] Cold launch (`XCTApplicationLaunchMetric`) <= 2 s.
- [ ] Launch-to-usable wallet list observed within 2 s from terminated state.
- [ ] Normal save: user tap on Save to committed/refreshed row <= 500 ms
      (exclude media/network). Also record repository-level `PerformanceTests`
      if the device has no real Trallet data.
- [ ] Scroll 1,000-transaction wallet: no visible jank sustained; record
      scrolling/hitch metrics from Xcode report.
- [ ] Repeated receipt viewing/scrolling: run Instruments Allocations/Leaks on
      device with 1,000-row seed; no unbounded memory growth or leaks.
- [ ] Rapid repeated Save taps: exactly one transaction created.
- [ ] Background/foreground and repeated terminate/relaunch: data intact, no
      duplicates or data loss.

## Accessibility manual checks (T5.4)

- [ ] VoiceOver traversal of wallet list, wallet creation, transaction form,
      transaction detail, filter sheet, budget editor, Insights chart/text,
      export alert, Profile, About, Privacy, reset alert. Reading order is
      logical; currency amounts include code and locale digits; headings and
      buttons announced with traits.
- [ ] Dynamic Type: set device to largest accessibility size
      (Settings > Accessibility > Display & Text Size > Larger Text, maximum).
      Verify the eight study tasks remain completable; no critical text clipped
      or controls off-screen; landscape rotation on large iPhone.
- [ ] Light and dark appearance: verify text/background contrast on primary
      screens; Increase Contrast enabled in Accessibility settings.
- [ ] Reduce Motion enabled: splash/budget/insights animations do not play or
      are minimized.
- [ ] Minimum 44 pt hit targets for nav bar items, tab bar, filter button,
      form fields, sheet buttons; check VoiceOver explores no duplicate or
      unlabeled controls.
- [ ] Small iPhone (e.g., iPhone SE/12) and large iPhone layouts; supported
      iPad layout in portrait and landscape (no separate iPad redesign).

## Offline / permission-denied manual checks (T5.4)

- [ ] Enable Airplane Mode (Wi-Fi and cellular off).
- [ ] Create a wallet (manual FX rate if overseas) offline.
- [ ] Record and edit cash/card expenses offline; add a top-up.
- [ ] Deny camera, photo and location permissions on first prompt; verify
      manual entry, typed location, receipts (photo picker requires no
      permission), budget, Insights, CSV export and profile settings all work.
- [ ] Search a place: confirm typed place name works when network/denied; no
      core flow depends on map search.
- [ ] Generate CSV export offline and cancel the share sheet; confirm staging
      cleanup and that previous exports are preserved after Reset All Data.
- [ ] Relaunch offline: all synthetic data persists.

## Dynamic Type verification at AX sizes (simulator evidence can supplement)

Automated simulator runs set content size externally with
`xcrun simctl ui <device> content_size accessibility-extra-extra-extra-large`
and capture screenshots under `Reports/screenshots/phase5/`; restore with
`xcrun simctl ui <device> content_size large`. Physical-device traversal with
VoiceOver remains required above.

## T5.6 | iPhone Duo Simulator only

Use an isolated store, isolated defaults and synthetic receipts. Verify the app’s displayed language on each run. Override any English-only test launch settings for Indonesian checks. Record results in `Reports/PHASE5_REPORT.md`. Start each destructive test from a fresh fixture. Restore simulator settings after testing.

### T5.6a | Build and identify the destination

- [x] Record branch, commit, local changes, build, Xcode version, iOS SDK and runtime. Check `xcodebuild -version`, `xcodebuild -showsdks`, `xcrun simctl list devices available` and `xcodebuild -project Trallet.xcodeproj -scheme Trallet -showdestinations`. — 2026-12-18: `main` @ `91a4bb5` + uncommitted changes; Xcode 27.3 (27C47); SDK 27.3; iPhone Duo iOS 27.3 (24C64), `76EA14D3-F4B9-4266-9948-B92D648F1F5C`.
- [x] Select the actual Duo simulator by destination ID. Verify a build with the iOS 27.1 SDK or later. Keep deployment at iOS 18. If the destination is missing, log the blocker and continue independent work. A generic resizable window does not establish a Duo pass. — Built with iOS 27.3 SDK and `CODE_SIGNING_ALLOWED=NO`; deployment target 18.0 unchanged; `build/duo-baseline-build.log`.

### T5.6b | Resize while using the app

Use Device Hub for poses without verified automation. Run each row. Record the supported orientations and poses exercised, including any gaps. Check tent, book and laptop positions where available.

| Done | Exercise | Expected result |
| --- | --- | --- |
| [x] | Launch closed on the outer display and open on the inner display. Rotate through portrait and both landscape directions where supported. | Correct first layout. Readable content, no blank regions from stale frames, no inaccessible controls. — Automated: `testHingePosesDisplaysAndRotationsKeepLayoutUsable` (outer 0 rad, inner π; three orientations; add button in-window/hittable). |
| [x] | Open → partially fold → close → reopen with Wallet Detail visible. Rotate in intermediate poses offered by Device Hub. | Same wallet, search text, filters, sort order and visible record. No repeated navigation or lost selection. — Automated hinge angles 0.6/1.2/2.2 rad outer and 2.2/1.6/0.8 rad inner; Wallet Detail preserved. Device Hub tent/book/laptop pose names still manual below. |
| [ ] | Resize inner-display Split View on each side. Open a sheet and change width. | Content reflows. System bars, keyboard and reserved regions leave actions reachable. Each sheet appears once. — **NOT RUN**: no reliable automation; manual steps below. |
| [x] | Resize with search active, then open Wallet options. Test Add, Filter, sorting and Archive/Restore on a separate fixture. | Hit targets follow the visible controls. No overlapping actions. Archived state still blocks writes. — Automated in Duo tests (`testDrafts…`, `testWalletOptions…`); Archive/Restore verified on outer and inner. |

**Manual pending steps (exact):**
1. In Device Hub, select the booted iPhone Duo (`76EA14D3-...`), open the Pose selector and choose each available tent/book/laptop pose in turn; for each, launch/activate Trallet on the seeded synthetic store, navigate Wallet Detail → Search (type `Food`) → Filters (Cash) → Sort → Archive/Restore; rotate through supported portrait/landscape and confirm the same record/search/filter/sort and reachable controls remain. Record pose names, orientation, results and screenshots in `Reports/PHASE5_REPORT.md`.
2. For inner Split View, open a second app (or app library) on the inner display so Trallet and the second app share the inner screen, then drag the split divider to narrow Trallet on each side (left/right), for three widths each side (≈1/3, 1/2, 2/3); repeat with Wallet Detail open and with Filters, Budget, Edit Transaction and Export CSV sheets open; verify reflow, single presentation, keyboard dismissal and no clipped controls. Record exact widths/orientations/results.
3. Open Export CSV on outer, then resize/unfold while the share popover is open; confirm the anchor remains valid or the presentation reflows, cancel without sharing, verify dismissal and cleanup. This is not covered by the automated dismiss test.

### T5.6c | Transaction regression

Use a USD wallet with a 400 budget. Add opening cash 500, a 100 top-up, a 75 cash expense with a synthetic receipt and a 50 card expense. Keep all entries inside the Insights period. Clear filters for totals.

| Step | Cash balance | Total spent | Budget left | Ledger entries including opening |
| --- | ---: | ---: | ---: | ---: |
| Initial | 525 | 125 | 275 | 4 |
| Save cash expense from 75 to 80 | 520 | 130 | 270 | 4 |
| Edit 80 to 90 and cancel | 520 | 130 | 270 | 4 |
| Relaunch after cancellation | 520 | 130 | 270 | 4 |

- [x] Start editing on the outer display. Change 75 to 80. With the keyboard visible, unfold and fold back. Check draft, category, payment type, focus and receipt. Save once. — Automated on Duo using `-uitest-seed-duo` (inner→outer→inner; symmetric to checklist); draft 80, category/payment, keyboard focus and receipt survived; saved once. `testEditAcrossFoldPreservesDraftReceiptTotalsSaveCancelAndRelaunch`.
- [x] Without a pull-to-refresh or restart, verify 80 on Transaction Detail and Wallet Detail. Check the wallet list, Budget and Insights against the table wherever those values appear. Insights excludes funding and reports 80 cash plus 50 card. — All verified immediately in same UI test; Wallet Detail 520/80/270, list 520, Insights 130 total / 80 cash / 50 card, four rows.
- [x] Start the next edit on the inner display. Change 80 to 90, close and reopen, then cancel. Confirm the receipt and original 80 expense survive cancellation and relaunch. Check for duplicates. — Reverse fold outer→inner→outer, Cancel→Discard; 80/receipt/4 rows survived relaunch.
- [x] Repeat a resize with the new transaction form and Budget editor open separately. Preserve draft values. Cancel each form and verify unchanged data. — `testDraftsSelectionSearchFiltersSortingAndScrollSurviveResizing` passed; drafts 25/450, category/payment/location pickers, search, filter, sort and scroll preserved; cancelled data unchanged.

### T5.6d | Usability and accessibility

- [x] Check Wallets, Wallet Detail, receipt thumbnails, transaction forms, Budget, Insights charts and labels, and Profile’s last row on both displays. Verify amount alignment, 44 × 44 pt controls, keyboard dismissal and logical accessibility focus. — Automated accessibility audits (`hitRegion`, `sufficientElementDescription`) pass on outer/inner Wallets, Wallet Detail and Insights; visual review of captures and hierarchy confirms clear labels; custom filter 44×44 pt, system tab items 44×58 pt; Profile About/Appearance rows ≥44 pt; VoiceOver manual traversal remains a T5.4 device item.
- [x] Exercise English and Indonesian, light and dark appearance and default and largest accessibility text on both displays. Inspect long wallet names and localized amounts. Verify M5-7, especially `WalletStatusCell`. Record any clipping by configuration. — 8 configurations × both displays passed (`testLocalizationAppearanceAndTextSizeOnBothDisplays`); M5-7 now wraps `USD` / `525.00` without ellipsis on Duo outer (`testLargestAccessibilityTextWalletSummaryOnOuterDisplay`); Indonesian dated caption localized and verified in capture.
- [ ] Open Export CSV and resize. Check the share presentation and anchor. Cancel without sharing. Verify dismissal and cleanup. Confirm no duplicate export or navigation. — PARTIAL: Export confirmation Cancel verified; full export presented share sheet on inner and an in-window popover on outer, anchored to Wallet options; dismissed with popover dismiss region/cleanup; Alert/CSV UI passed on both displays. **Resize while the share sheet itself is open remains in the manual steps above** (not automated).

### T5.6e | App Store screenshot candidates

Apple lists the Duo screenshot requirement from April 2027 for builds using the iOS 27.1 SDK or later. Trallet’s QA target is four native PNGs. T6.2 rechecks App Store Connect requirements and reviews the release build before submission.

| Display | Portrait pixels | Landscape pixels | English candidate | Indonesian candidate |
| --- | --- | --- | --- | --- |
| Outer | 1398 × 2034 | 2034 × 1398 | [x] Wallet Detail — `outer/en-wallet-detail-portrait.png` | [x] Wallet Detail — `outer/id-wallet-detail-portrait.png` |
| Inner | 2007 × 2853 | 2853 × 2007 | [x] Insights — `inner/en-insights-portrait.png` | [x] Insights — `inner/id-insights-portrait.png` |

- [x] Choose one listed orientation per candidate. Capture directly from the selected simulator at native size. Show a populated synthetic trip. Exclude simulator chrome, frames, debug overlays, keyboards and personal information. Do not stretch or crop existing images. — Native `simctl io screenshot` from seeded `Duo Trip`; raw alpha captures kept separately in `qa/raw/`; lossless RGB conversion only, no resize/crop.
- [x] Save under `Reports/screenshots/phase5/iphone-duo/outer/` or `inner/`. Use names such as `en-wallet-detail-portrait.png` and `id-insights-landscape.png`. Keep accessibility and diagnostic captures separate from candidates. — actual files use portrait for both displays (`en/id-wallet-detail-portrait.png`, `en/id-insights-portrait.png`).
- [x] Run `sips -g pixelWidth -g pixelHeight -g hasAlpha <file>` for each PNG. Require the listed dimensions and no alpha channel. Visually review legibility and localization. Record path, display, locale, orientation, screen, build and validation output. Flag any missing candidate. — all four: `hasAlpha: no`, 3 samples; outer 1398×2034, inner 2007×2853; reviewed in `Reports/PHASE5_REPORT.md`.

### T5.6f | Regression and evidence

- [x] Add or extend targeted tests for the draft, single update, cancel and immediate totals. Use manual Device Hub steps for transitions without supported automation. Record automated and manual results separately. — Added `TralletTests/FoldableCompatibilityTests.swift` and `TralletUITests/FoldableCompatibilityUITests.swift` (pose, continuity, drafts/search/filter/sort, options/export, matrix, audits, M5-7, capture driver); manual Device Hub steps listed above.
- [x] Run relevant build, unit and UI checks on Duo. Smoke-test the affected routes on a standard iPhone and iPad simulator. Verify no new constraints, clipping, navigation or ledger regressions. Keep the existing CI destination. Record the actual selected simulator for every run. — Duo unit 286/0 failures; Duo UI listed in report; iPhone 17 (`CA7C63A6-...`) 9/9 passed; iPad Pro 11-inch M5 (`B32A5367-...`) 9/9 passed; CI destination unchanged.
- [x] Record evidence per check. Log reproducible defects in `Reports/PHASE5_DEFECT_LOG.md` with steps, severity and retest results. Leave failures, blocked checks and untested poses open. T5.6 requires all six checks and no open critical or high defects. — D5-17–D5-21 logged; T5.6b Split View/Device Hub poses and capture integration left open in TASKS; parent T5.6 unchecked.

Apple references reviewed 2026-12-18. [Prepare for iPhone Duo](https://developer.apple.com/iphone-duo/prepare/), [testing guidance](https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo), [design guidance](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) and [App Store Connect screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).


---

## S021 physical-device execution results (2026-12-18)

Devices used serially with existing team signing, isolated temporary store/defaults per launch, 0.1.0 build 5 developer installs upgraded in place (no uninstall/reset). Device IDs omitted.

| Check | iPhone 12 (iOS 27.2.1, dark) | iPhone 11 (iOS 18.7.8, light) | Status |
|---|---|---|---|
| Cold launch `XCTApplicationLaunchMetric` ≤ 2 s | 0.594 s avg | 0.248 s avg | PASS |
| Launch → usable wallet list ≤ 2 s (app signpost) | 1.154 s avg | 1.095 s avg | PASS |
| Save tap → committed/refreshed wallet ≤ 500 ms (signpost; excludes modal animation) | 7.8 ms avg | 9.9 ms avg | PASS |
| 1,000-tx scroll completes; memory bounded | 3 swipes 10.2 s (XCUITest overhead); peak 22.0 MB, no growth | 3 swipes 9.3 s; peak 22.5 MB, no growth | PASS (see T5.3 caveat) |
| Rapid double-save / background-foreground / 2× relaunch | one row; 4 rows preserved | one row; 4 rows preserved | PASS |
| English core journey | PASS (1/1) | Not separately run (English verified on iPhone 12 + simulator) | PASS on iPhone 12 |
| Indonesian core journey | PASS (1/1, region dot formatting) | PASS (1/1, region comma formatting: `USD 500,00`, `USD 46,88`, `IDR 500.000,00`) | PASS both |
| Manual FX input with decimal separator, FX detail, receipt source, location manual, validation/discard alerts, filters, budget, Insights, CSV alert/share, Profile/About/Privacy | Covered in journeys | Covered in journeys | PASS |
| Largest Dynamic Type (launch override `UICTContentSizeCategoryAccessibilityXXXL`) Wallet Status summary (M5-7) | PASS; screenshot `Reports/screenshots/phase5/device/iphone12-ax_M5_7_WalletSummary.png` | PASS; screenshot `.../iphone11-ax_M5_7_WalletSummary.png` | PASS |
| Denied location prompt → manual place/save; offline budget | `PrivacyOfflineUITests` PASS | Not run on device (simulator PASS) | Partial |
| Accessibility audits (hit region, element description, contrast) wallet flow/forms/filters/export/Insights/budget/Profile/About/Privacy/reset | 3/3 audit tests passed (plus M5-7 retest) | AX M5-7 retest passed | PASS on iPhone 12 + M5-7 on both |
| About navigation on iOS 18 | n/a | PASS after safe-area fix (`Phase3UITests/testAboutAndPrivacyScreens`) | PASS |
| Airplane Mode (Wi-Fi + cellular off) full journey | NOT RUN (manual) | NOT RUN (manual) | NOT RUN |
| Denied camera + photo picker selection | NOT RUN (manual) | NOT RUN (manual) | NOT RUN |
| VoiceOver traversal, reading order, traits | NOT RUN (manual observation required) | NOT RUN (manual) | NOT RUN |
| Largest device text-size setting (Settings UI), Reduce Motion, Increase Contrast, device rotation/device contrast | NOT RUN (manual; AX launch override and simulator settings covered) | NOT RUN (manual) | NOT RUN |
| Reset All Data on device in proven isolated store | NOT RUN on device (simulator isolated tests PASS) | NOT RUN | NOT RUN |
| Instruments Allocations/Leaks trace with repeated receipt viewing | NOT RUN | NOT RUN | NOT RUN |

### Consolidated tap-by-tap checklist for remaining manual checks (both phones)

Do these only with synthetic/test data and an isolated/empty Trallet store; do not run on a device with real Trallet data unless using a separate test device.

1. **Confirm language/region on each phone:** Settings → General → Language & Region → Preferred Languages: iPhone 12 English, iPhone 11 Bahasa Indonesia. Note Region (used for decimal/grouping) separately. For iPhone 12 Indonesian verification, either change the app language in Trallet's per-app language settings (Settings → Trallet → Preferred Language → Bahasa Indonesia) or rely on the launch-override run already executed. Verify displayed examples: Indonesian region `USD 500,00`, `IDR 500.000,00`; non-ID region shows dot/comma accordingly.
2. **Airplane Mode (both phones):** Control Center → Airplane Mode on → confirm Wi-Fi and Cellular off. Launch Trallet with an isolated synthetic store → create wallet (including manual FX rate) → add cash/card expense → edit → top-up → search/filter → set budget → open Insights → enter manual location → export CSV and cancel share sheet → Profile/About/Privacy → force-quit and relaunch → confirm data persists. Turn Airplane Mode off afterward.
3. **Denied permissions (both phones, fresh isolated store):** Settings → Privacy & Security → Location Services → Trallet → Never (or reset location permission for Trallet). In Trallet: Add transaction → Location → Choose on Map: deny prompt if shown; return and use Enter Name Manually. Receipts: tap Add Image → Camera: deny camera prompt; return and confirm manual cash entry still saves. Tap Add Image → Gallery: select a synthetic image via the system PHPicker (no photo permission prompt expected); cancel share; never select real images.
4. **VoiceOver (both phones):** Settings → Accessibility → VoiceOver → On. With the synthetic wallet: swipe through wallet list, wallet detail (announce balance/income/expense and actions), New Wallet/New Transaction fields, Categories, Filter sheet, Budget, Insights chart summary/text, Export alert, Profile, About, Privacy, reset alert. Confirm logical focus order, labels/values announce currency code and localized wording, no unlabeled controls, 44×44 pt targets, and double-tap activates the focused control. Turn VoiceOver off.
5. **Dynamic Type / Reduce Motion / Increase Contrast (both phones):** Settings → Accessibility → Display & Text Size → Larger Text → maximum accessibility size; verify the eight core tasks remain usable and M5-7 labels wrap without truncation; repeat in landscape if used. Enable Reduce Motion (confirm splash/Insights/Budget animations respect it), then disable. Enable Increase Contrast and toggle Appearance Light/Dark in Control Center; verify text/background contrast and restore original appearance (iPhone 12 was dark, iPhone 11 light).
6. **Reset All Data (isolated store only):** Confirm Trallet is using a fresh synthetic/empty store. Profile → Reset All Data → Cancel: confirm data unchanged. Repeat → Reset All Data: confirm wallets/transactions/preferences cleared while previously shared export files outside the app remain. Do not run this on a device whose Trallet store contains real data.

Record actual outcomes in `Reports/PHASE5_VERIFICATION_LOG.md`/`Reports/PHASE5_REPORT.md`; leave any unchecked step open.
