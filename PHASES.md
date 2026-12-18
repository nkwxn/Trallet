# Trallet | Execution Roadmap

Status: proposed plan, 2026-12-06; Phase 0 complete (2026-12-06), Phase 1 complete (2026-12-12), Phase 2 complete (2026-12-16), Phase 3 complete (2026-12-16; see `Reports/PHASE3_REPORT.md`), Phase 4 complete (2026-12-17; see `Reports/PHASE4_REPORT.md`). TASKS.md is the canonical completion tracker. Phase numbers are sequencing, not calendar estimates. Start with Phase 0. Do not begin feature work before the relevant foundation gate is satisfied.

## Phase 0 | Establish baseline

Goal: reproduce the existing app and obtain trustworthy regression evidence. Tasks T0.1–T0.4.

Deliverables: clean simulator build, baseline flow inventory, test targets and synthetic legacy fixture, asset/reference and privacy audit. Document any pre-existing failure and effective build settings. Exit: baseline builds or an owner-approved remediation is completed; fixture opens; critical risks have explicit tasks; no production data touched.

## Phase 1 | Correctness and persistence — COMPLETE (2026-12-12)

Goal: make wallet transactions reliable before introducing new spending insights. Tasks T1.1–T1.8 (all complete; see TASKS.md evidence and `PHASE1_REPORT.md`).

Deliverables: Money value type, pure ledger, tested versioned migration, shared repository, atomic UIKit CRUD, stable IDs, save failure/recovery, legacy media preservation and optional network decoupling. Exit: all critical domain/repository/migration tests pass; legacy records survive upgrade; edit/delete/relaunch totals reconcile; duplicate wallet names and retries do not cross-contaminate or duplicate entries. Existing UIKit flows remain usable.

## Phase 2 | Design foundation and wallet usability — COMPLETE (2026-12-16; manual accessibility/appearance pass outstanding)

Goal: make the current experience coherent and accessible without rewriting it. Tasks T2.1–T2.5.

Deliverables: verified named color tokens, malformed asset repair, dynamic typography and reusable components, wallet metadata/archive, searchable transaction history and better entry states. Exit: both appearance modes and large text render correctly, filters preserve wallet isolation, archive/delete guards hold, regression checks pass.

## Phase 3 | Profile and budget (SwiftUI) — COMPLETE (2026-12-16)

Goal: ship useful new destinations and preserve hybrid navigation. Tasks T3.1–T3.4 (all complete; see TASKS.md evidence and `Reports/PHASE3_REPORT.md`).

Deliverables: Profile settings with home currency and theme, About/privacy/reset, per-wallet budget editor and progress card. Exit: settings survive relaunch, legacy currency preference is preserved, theme applies across frameworks, budgets reconcile after edits/deletes, reset flow is confirmed and tested using isolated data. No account or backend. Verified exit evidence: 206 unit/integration + 32 UI tests pass, Debug and Release simulator builds succeed, light/dark and AX XXXL checks captured for the new screens; outstanding manual items (physical device, VoiceOver traversal, increased contrast, iPad/landscape) are listed in the report.

## Phase 4 | Insights and export — COMPLETE (2026-12-17)

Goal: turn the ledger into a useful post-trip report. Tasks T4.1–T4.3 (all complete; see TASKS.md evidence and `Reports/PHASE4_REPORT.md`).

Deliverables: per-wallet SwiftUI spending analysis, accessible Swift Charts, safe CSV generation and native sharing. Exit: insights and export reconcile with exact ledger values, missing currency/date metadata is disclosed, funding excluded from spend, CSV handles special characters and malicious formulas, offline use works. No global mixed-currency aggregation. Verified exit evidence: 263 unit/integration + 38 UI tests pass at default light (301 total, 0 failures); Debug and Release simulator builds succeed; Phase 4 journeys pass in dark appearance and a focused AX XXXL Insights journey passes at the largest text size; light/dark/AX screenshots are in `Reports/screenshots/phase4/`. Physical-device, VoiceOver traversal, increased-contrast, iPad/landscape and a full multi-wallet AX XXXL run remain manual/Phase 5 verification.

## Phase 5 | Quality hardening

Goal: validate full journeys across conditions and devices. Tasks T5.1–T5.6.

Deliverables: CI, end-to-end tests, performance measurements, permission/security review, localization and accessibility pass, formative usability test. Exit: CI and regression suite green, performance targets measured, usability issues triaged and release-blocking issues fixed; no unresolved critical/high-severity defects. If a target is missed, fix or record owner-approved scope/target revision with evidence.

Additional exit criterion (2026-12-18). Complete T5.6 on iPhone Duo Simulator. Show continuity across both displays, readable system and custom controls, correct ledger updates and standard iPhone/iPad regression results. Send four verified screenshot candidates to T6.2 for release review. Track each open check in `TASKS.md`.

Implementation status (2026-12-17, S020): T5.2 complete with 55 UI tests (see TASKS/PHASE5_REPORT). Independent engineering for T5.1/T5.3/T5.4/T5.5 is implemented and verified on simulator (CI hardening + pinned Xcode + step logs, UIKit localization extraction/catalog/InfoPlist/Main strings, expanded accessibility audits/contrast/Dynamic Type fixes, offline+denied-location UI tests, 1,000-row benchmarks/stress tests, usability session log/script). Phase 5 is **not complete**: remote CI green run on the new commit (requires push), physical-device performance + VoiceOver/Reduce Motion/Increase Contrast/airplane-mode manual checks (paired iPhones offline), largest-AX wallet-status truncation (M5-7), pre-existing machine translations review (M5-6), credential rotation (A5-1), armv7/DEVELOPMENT_TEAM decisions and ≥5 participant usability sessions remain pending.

## Phase 6 | Release candidate and portfolio

Goal: produce a distribution-ready candidate with evidence. Tasks T6.1–T6.4. T6.1 requires T5.1 through T5.6. T6.2 reviews T5.6 captures alongside standard iPhone and iPad assets against current App Store Connect rules.

Deliverables: real-device smoke test, upgrade verification, validated signed archive and TestFlight build (owner authorized), privacy/support materials and portfolio case study. Exit: every P0 requirement in PRD verified; all release-blocking tasks complete; actual privacy disclosures reviewed; rollback/recovery instructions documented; owner approves release. App Store publication is a separate owner action. No claim of production readiness before these gates pass.

## Deferred work (not part of release gate)

T7.1: optional live FX provider only after review of terms, security, cost and offline behavior. Any other work requires a PRD change. Avoid promising future features in release materials.

## Change control

For each phase: pick a task, verify dependencies, implement, test, update TASKS and MEMORY. Do not tick an exit gate solely because files exist. Keep each task independently reviewable. If a dependency is blocked, record the reason and choose a genuinely independent task only; do not bypass a correctness gate. No calendar or staffing assumptions are imposed.
