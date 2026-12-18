# Trallet | Phase 5 quality hardening

Proposed revision for [Trallet at 91a4bb5](https://github.com/nkwxn/Trallet/tree/91a4bb51756bb9f2458ff2ea5614f112e0638255), 18 December 2026.

T5.6 adds foldable compatibility as a Trallet release gate. Apple lists April 2027 as the start date for Duo screenshots on builds using the iOS 27.1 SDK or later. The four-image goal below belongs to Trallet. Use the companion patch to preserve the complete evidence for T5.1 through T5.5 in `TASKS.md`.

## Phase 5 | Quality hardening

| Task | Status in the reviewed checklist | Evidence needed to close |
| --- | --- | --- |
| T5.1 CI and reproducibility | Open | Green remote run for the current revision, destination, logs and test artifacts. |
| T5.2 Full UI regression | Complete in S020 | Retain the 55-test result with its original build. Record new runs separately. |
| T5.3 Performance and reliability | Open | Complete the existing benchmark and reliability checks against PRD targets. |
| T5.4 Accessibility, localization and privacy | Open | Finish the remaining manual review, M5-7, M5-6 and security follow-ups. |
| T5.5 Usability and bug triage | Open | Complete five or more consenting participant sessions, triage issues and retest fixes. |
| T5.6 Foldable device compatibility | New, open | Verify transitions, ledger continuity, accessibility, screenshots and regressions in Simulator. |

### Foldable compatibility and screenshot readiness

- [ ] T5.6 Foldable device compatibility, starting with iPhone Duo Simulator (P0, T5.2). Coordinate accessibility checks with T5.4. Follow `Reports/PHASE5_MANUAL_CHECKLIST.md`, section T5.6.
  - [ ] T5.6a Establish the baseline. Record revision, Xcode, iOS SDK, runtime and exact simulator destination. Build with the iOS 27.1 SDK or later. Keep the iOS 18 deployment target.
  - [ ] T5.6b Exercise both displays. Launch closed and open. Fold and unfold during use. Rotate in supported poses, check partial folds and resize in inner-display Split View. Keep navigation, amounts and controls clear of system bars and reserved regions.
  - [ ] T5.6c Verify ledger continuity. Resize mid-edit with a receipt and keyboard open. Save once. Confirm one update, correct totals on every affected screen without refresh, and persistence after relaunch. Repeat with Cancel and verify unchanged data.
  - [ ] T5.6d Check usability. Cover Wallets, filters, Wallet options, archive/restore, Budget, Insights, CSV sharing and Profile. Check English and Indonesian, light and dark, default and largest accessibility text, focus order and 44 × 44 pt targets. Retest M5-7.
  - [ ] T5.6e Produce screenshot candidates. Save one clean native PNG per display per language using synthetic trips. Verify pixel dimensions, no alpha channel and accurate content. Link the four approved QA candidates to T6.2.
  - [ ] T5.6f Verify fixes. Add targeted regression coverage, run relevant tests on Duo and smoke-test a standard iPhone and iPad simulator. Log defects, results and evidence paths in `Reports/PHASE5_REPORT.md`. Leave blocked checks open.

Close T5.6 only after all six checks pass, with reproducible evidence and no unresolved critical or high defects in scope. Simulator evidence covers T5.6 only. T6.2 owns release screenshots and final approval.

Planned on 2026-12-18. Duo testing and screenshot capture are pending.

## Documents to amend

| File | Amendment |
| --- | --- |
| `TASKS.md` | Add T5.6a through T5.6f. Extend T6.1 and T6.2 dependencies. Preserve all earlier status and evidence. |
| `PHASES.md` | Require the new checks for Phase 5 exit. Route verified assets to Phase 6. |
| `PRD.md` | Add resizing, data continuity and accessibility to non-functional requirements. |
| `DESIGN.md` | Specify reflow, vertical controls, safe areas, target sizes and text scaling. |
| `ARCHITECTURE.md` | Describe layout updates independent of navigation, drafts and persistence. |
| `Reports/PHASE5_MANUAL_CHECKLIST.md` | Add the simulator procedure below. |
| `Reports/PHASE5_REPORT.md` | Start with six unexecuted checks. Add actual results after the run. |
| `MEMORY.md` | Record scope, verification status and next action. |

Update `Reports/PHASE5_DEFECT_LOG.md` only for reproduced defects or verified retests. Preserve unrelated CI and release approvals.

## T5.6 | iPhone Duo Simulator only

Use an isolated store, isolated defaults and synthetic receipts. Verify the app’s displayed language on each run. Override any English-only test launch settings for Indonesian checks. Record results in `Reports/PHASE5_REPORT.md`. Start each destructive test from a fresh fixture. Restore simulator settings after testing.

### T5.6a | Build and identify the destination

- [ ] Record branch, commit, local changes, build, Xcode version, iOS SDK and runtime. Check `xcodebuild -version`, `xcodebuild -showsdks`, `xcrun simctl list devices available` and `xcodebuild -project Trallet.xcodeproj -scheme Trallet -showdestinations`.
- [ ] Select the actual Duo simulator by destination ID. Verify a build with the iOS 27.1 SDK or later. Keep deployment at iOS 18. If the destination is missing, log the blocker and continue independent work. A generic resizable window does not establish a Duo pass.

### T5.6b | Resize while using the app

Use Device Hub for poses without verified automation. Run each row. Record the supported orientations and poses exercised, including any gaps. Check tent, book and laptop positions where available.

| Done | Exercise | Expected result |
| --- | --- | --- |
| [ ] | Launch closed on the outer display and open on the inner display. Rotate through portrait and both landscape directions where supported. | Correct first layout. Readable content, no blank regions from stale frames, no inaccessible controls. |
| [ ] | Open → partially fold → close → reopen with Wallet Detail visible. Rotate in intermediate poses offered by Device Hub. | Same wallet, search text, filters, sort order and visible record. No repeated navigation or lost selection. |
| [ ] | Resize inner-display Split View on each side. Open a sheet and change width. | Content reflows. System bars, keyboard and reserved regions leave actions reachable. Each sheet appears once. |
| [ ] | Resize with search active, then open Wallet options. Test Add, Filter, sorting and Archive/Restore on a separate fixture. | Hit targets follow the visible controls. No overlapping actions. Archived state still blocks writes. |

### T5.6c | Transaction regression

Use a USD wallet with a 400 budget. Add opening cash 500, a 100 top-up, a 75 cash expense with a synthetic receipt and a 50 card expense. Keep all entries inside the Insights period. Clear filters for totals.

| Step | Cash balance | Total spent | Budget left | Ledger entries including opening |
| --- | ---: | ---: | ---: | ---: |
| Initial | 525 | 125 | 275 | 4 |
| Save cash expense from 75 to 80 | 520 | 130 | 270 | 4 |
| Edit 80 to 90 and cancel | 520 | 130 | 270 | 4 |
| Relaunch after cancellation | 520 | 130 | 270 | 4 |

- [ ] Start editing on the outer display. Change 75 to 80. With the keyboard visible, unfold and fold back. Check draft, category, payment type, focus and receipt. Save once.
- [ ] Without a pull-to-refresh or restart, verify 80 on Transaction Detail and Wallet Detail. Check the wallet list, Budget and Insights against the table wherever those values appear. Insights excludes funding and reports 80 cash plus 50 card.
- [ ] Start the next edit on the inner display. Change 80 to 90, close and reopen, then cancel. Confirm the receipt and original 80 expense survive cancellation and relaunch. Check for duplicates.
- [ ] Repeat a resize with the new transaction form and Budget editor open separately. Preserve draft values. Cancel each form and verify unchanged data.

### T5.6d | Usability and accessibility

- [ ] Check Wallets, Wallet Detail, receipt thumbnails, transaction forms, Budget, Insights charts and labels, and Profile’s last row on both displays. Verify amount alignment, 44 × 44 pt controls, keyboard dismissal and logical accessibility focus.
- [ ] Exercise English and Indonesian, light and dark appearance and default and largest accessibility text on both displays. Inspect long wallet names and localized amounts. Verify M5-7, especially `WalletStatusCell`. Record any clipping by configuration.
- [ ] Open Export CSV and resize. Check the share presentation and anchor. Cancel without sharing. Verify dismissal and cleanup. Confirm no duplicate export or navigation.

### T5.6e | App Store screenshot candidates

Apple lists the Duo screenshot requirement from April 2027 for builds using the iOS 27.1 SDK or later. Trallet’s QA target is four native PNGs. T6.2 rechecks App Store Connect requirements and reviews the release build before submission.

| Display | Portrait pixels | Landscape pixels | English candidate | Indonesian candidate |
| --- | --- | --- | --- | --- |
| Outer | 1398 × 2034 | 2034 × 1398 | [ ] Wallet Detail | [ ] Wallet Detail |
| Inner | 2007 × 2853 | 2853 × 2007 | [ ] Insights | [ ] Insights |

- [ ] Choose one listed orientation per candidate. Capture directly from the selected simulator at native size. Show a populated synthetic trip. Exclude simulator chrome, frames, debug overlays, keyboards and personal information. Do not stretch or crop existing images.
- [ ] Save under `Reports/screenshots/phase5/iphone-duo/outer/` or `inner/`. Use names such as `en-wallet-detail-portrait.png` and `id-insights-landscape.png`. Keep accessibility and diagnostic captures separate from candidates.
- [ ] Run `sips -g pixelWidth -g pixelHeight -g hasAlpha <file>` for each PNG. Require the listed dimensions and no alpha channel. Visually review legibility and localization. Record path, display, locale, orientation, screen, build and validation output. Flag any missing candidate.

### T5.6f | Regression and evidence

- [ ] Add or extend targeted tests for the draft, single update, cancel and immediate totals. Use manual Device Hub steps for transitions without supported automation. Record automated and manual results separately.
- [ ] Run relevant build, unit and UI checks on Duo. Smoke-test the affected routes on a standard iPhone and iPad simulator. Verify no new constraints, clipping, navigation or ledger regressions. Keep the existing CI destination. Record the actual selected simulator for every run.
- [ ] Record evidence per check. Log reproducible defects in `Reports/PHASE5_DEFECT_LOG.md` with steps, severity and retest results. Leave failures, blocked checks and untested poses open. T5.6 requires all six checks and no open critical or high defects.

Apple references reviewed 2026-12-18. [Prepare for iPhone Duo](https://developer.apple.com/iphone-duo/prepare/), [testing guidance](https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo), [design guidance](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) and [App Store Connect screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).
