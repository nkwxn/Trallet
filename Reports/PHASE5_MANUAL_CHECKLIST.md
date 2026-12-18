# Phase 5 Manual Verification Checklist (Device / Human-in-the-Loop)

Complete these checks on a named physical iPhone and iPad (or landscape iPad
simulator) with synthetic data only. Record model, iOS version, Xcode version
and build SHA in the report. Automated simulator evidence is recorded in
`Reports/PHASE5_REPORT.md` and must not be confused with these device checks.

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
