# Trallet | Session Continuity

Purpose: concise, factual repository memory shared by Codex, Claude Code and future contributors. Read at session start and update before session end, including incomplete sessions. This is not the source of truth for code, scope or task completion. AGENTS defines behavior; PRD defines scope; ARCHITECTURE and DESIGN define contracts; TASKS tracks evidence.

## Current state (2026-12-06)

- Repository: https://github.com/nkwxn/Trallet, default branch main. Starting commit `b0d56b3` (maintainer added planning docs and the Analysis tab). Working tree now carries the T1.5b fix (uncommitted) plus `.kilo/plans/`.
- Initial app: Swift/UIKit storyboards/XIB, SwiftUI TabContainerView, existing wallet wrapper, Core Data Wallet/Transaction, placeholder Analysis and Profile tabs. App target iOS 18.0, Swift 5 language mode. TralletTests/TralletUITests and a shared `Trallet` scheme now exist (T1.5b). Existing app originated as an Apple Developer Academy Nano Challenge project.
- Current phase: Phase 0. T0.1 and T1.5b complete (evidence in TASKS). Next task: T0.2 legacy flow audit; T0.3 remains open for missing-date/malformed-legacy fixtures; T0.4 pending.
- Documentation status: eight root-level planning documents plus `.kilo/plans/` (T0.1 and bug-fix plans). PRD §3/§6, DESIGN §7 amended for the Analysis tab; ARCHITECTURE §1 updated for the fixed update path and refresh chain; TASKS records T1.5b with evidence. T0.1 and T1.5b verified; no commits made.

## Standing decisions

| Decision | Rationale / status |
|---|---|
| Existing UI remains UIKit; new feature UI uses SwiftUI | Explicit owner requirement. Existing SwiftUI tab shell remains. |
| Incremental modernization; keep Core Data and current lifecycle | Proposed; avoid rewrite and preserve data. |
| Local-only single-user MVP; no login/backend/cloud sync | Proposed scope boundary; offline core workflows. |
| Minor-unit money, shared ledger/repository, versioned migration | Proposed architecture; critical prerequisite for new financial features. |
| One accounting currency per trip, optional home conversion snapshot | Proposed scope; avoid mixed-currency sums; manual FX first. |
| Profile, budget, insights, CSV export | Proposed v1 features; owner review before expanding scope. |
| Keep current brand palette and repair malformed card asset | Verified asset issue; proposed controlled rename and accessibility tokens. |
| Analysis tab retained in tab container | Maintainer decision 2026-12-06; PRD/DESIGN amended. Tab content is owner-defined future scope; wallet-scoped only, no mixed-currency aggregation. |
| Transaction edits reconcile cached totals from the ledger | Implemented 2026-12-06 (T1.5b): single save, rollback on failure; create path uses the same reconcile. Income totals exclude the protected opening entry while cash balance includes it. Repository-based design supersedes this transitional adapter in T1.4/T1.5. |

## Risks and open decisions

- T0.1 resolved 2026-12-06: Xcode 27.2 (27B52) on macOS 27.2.1; iPhone 18 Pro simulator (iOS 27.2); clean build and clean rebuild succeeded, 0 errors, 6 warnings. Evidence in TASKS.
- Resolved 2026-12-06: shared `Trallet` scheme and TralletTests/TralletUITests exist (T1.5b). T0.3 still needs missing-date/malformed-legacy fixtures and CI wiring (T5.1).
- T0.2: verify exact legacy card currency denomination, opening balance and totals. Do not infer rates or amounts during migration. Update reconciliation fixed 2026-12-06 (T1.5b); deleteTransaction still uses name matching and array mutation (T1.4/T1.5). Money arithmetic remains Double inside the transitional adapter until T1.4.
- T0.4: audit card asset name containing U+0010, FX source/credential handling, permissions and tracked user-specific project files. No secret values in this document.
- T1.3: validate old store migration and transformable attachments/locations. Confirm safe backup/recovery behavior on synthetic fixtures.
- Owner review: MVP scope, manual FX policy, proposed receipt limits, target performance metrics, release/distribution and any dependency changes. Optional live FX remains deferred.

## Session log

### 2026-12-06 | S001 | Planning and repository audit

- Branch/ref reviewed: main (tree SHA above). Local working branch: not inspected; no local clone edited.
- Task: documentation planning, outside implementation checklist.
- Completed: inspected repository structure, app lifecycle, CoreDataHelper, Core Data model, major UIKit controllers, FX cell, Info.plist, SwiftUI tab wrapper and three color assets. Drafted AGENTS, CLAUDE, PRD, ARCHITECTURE, DESIGN, PHASES, TASKS and MEMORY.
- Files changed in deliverable: eight Markdown files only. No application source or remote modifications.
- Verification: source-level repository review; color components and spaces verified against Contents.json. App build/tests not run (no Xcode execution). No implementation status inferred from documentation.
- Blockers: no build/runtime baseline yet; legacy financial and media migration requires synthetic tests.
- Resume: place documents in repository root, review scope with maintainer, then run T0.1 commands from AGENTS and record actual output.

### 2026-12-06 | S002 | T0.1 baseline build executed

- Branch / starting commit: main `a3da161`, uncommitted Analysis-tab edit preserved.
- Task IDs / acceptance criteria: T0.1 — discover scheme/settings/destination, reproducible simulator build, record OS/result/warnings.
- Completed changes (paths and behavior): PRD.md §3/§6 and DESIGN.md §7 amended for maintainer-approved Analysis tab; MEMORY standing decision added; TASKS.md T0.1 checked with Evidence. No application source or project changes.
- Decisions (what, why, owner approval if required): retain Analysis tab and amend PRD/DESIGN instead of reverting the uncommitted change (maintainer decision this session).
- Verification (exact commands, actual result, skipped checks and reason): `xcodebuild -version` → Xcode 27.2 (27B52); `sw_vers` → macOS 27.2.1; `xcodebuild -list` → scheme/target `Trallet`; `-showdestinations` → iPhone 18 Pro iOS 27.2 (UDID 55B0ACB5-7790-4CEC-B155-FF19D15E4B09); `-showBuildSettings` → iOS 18.0, Swift 5.0, family 1,2; build + clean + build → both `BUILD SUCCEEDED`, 0 errors, 6 warnings; `simctl` bootstatus/install/launch → PID 7784 alive. No automated tests run: no test target exists until T0.3.
- Remaining work / known regressions: none introduced. Pre-existing model warnings (three insecure transformables, missing inverse) and storyboard Dynamic Type warning recorded for T0.4/T2.1.
- Blockers / dependencies: none for T0.1. T0.2 requires manual flow exercise on the simulator.
- Next action (task ID and first concrete step): T0.2 — exercise wallet create/detail and transaction create/edit/delete on the booted simulator using synthetic entries and record expected vs actual, focusing on `CoreDataHelper.updateTransaction`/`deleteTransaction` reconciliation defects.

### 2026-12-06 | S003 | T1.5b transaction update and UI synchronization fix

- Branch / starting commit: main `b0d56b3`; T1.5b changes uncommitted.
- Task IDs / acceptance criteria: T1.5b — immediate refresh after edit, ledger-reconciled balances/summaries, no duplicates or accumulation, rollback on failure, cancel unchanged, relaunch persistence, create/wallet flows intact.
- Completed changes (paths and behavior): `CoreDataHelper.updateTransaction` rewrite (all fields, ledger recompute, Bool + rollback, opening-balance and non-positive guards) with injectable `init(context:)`; `save()` returns Bool and rolls back; `NewTransactionController` income default, save-result branching and failure/protected alerts; `TransactionDetailController` restored `prevDelegate`, added `PreviousPageDelegate`/`onTransactionUpdated`, annotation dedup; `WalletDetailController` refresh closure; `AppDelegate` `-uitest-store-path`/`-uitest-seed` hooks; accessibility identifiers for tests; new TralletTests/TralletUITests targets + shared scheme (project.pbxproj, xcscheme).
- Decisions (what, why, owner approval if required): recompute cached totals from the authoritative transaction set (ARCHITECTURE §6) instead of incremental deltas; explicit delegate/closure refresh chain instead of notifications or viewWillAppear; UI-test isolation via a temporary SQLite store path (needed for relaunch test) instead of in-memory; test containers share the app's NSManagedObjectModel to avoid ambiguous entity descriptions; UI tests pin `en_US` so NumberFormatter output is deterministic.
- Verification (exact commands, actual result, skipped checks and reason): `xcodebuild ... build-for-testing` → `TEST BUILD SUCCEEDED`; `xcodebuild ... test` on iPhone 18 Pro (iOS 27.2) → `TEST SUCCEEDED`, 21 tests 0 failures (17 unit, 1 SQLite reopen, 3 UI journeys). Not run: device/signing validation, manual VoiceOver/Dynamic Type pass.
- Remaining work / known regressions: none introduced. Pre-existing roadmap items remain: deleteTransaction name matching/array mutation (T1.4/T1.5); Double money in the transitional adapter (T1.4); nil-date grouping quirks (T1.3/T2.4); T0.3 fixture gaps.
- Blockers / dependencies: none. UI tests require an iOS simulator; seed/store launch-arg hooks are test-only.
- Next action (task ID and first concrete step): T0.2 — audit remaining legacy flows on the simulator (delete transaction, top-up, wallet metadata) with synthetic data; record expected vs actual.

### 2026-12-06 | S004 | Post-review hardening for T1.5b

- Branch / starting commit: main `b0d56b3`; all changes still uncommitted.
- Task IDs / acceptance criteria: T1.5b review follow-ups — income-total semantics, create-path rollback safety, attachment preservation, DEBUG-gated test hooks, unused identifier.
- Completed changes (paths and behavior): income totals now exclude the protected Opening Balance funding entry (cash balance still includes it) with a shared `CoreDataHelper.openingBalanceCategory` constant; `createTransaction` derives totals through the shared reconcile in one save and removes the new transaction from the cached array when reconcile/save fails; `createNewWallet` removes appended objects on save failure; `updateTransaction` leaves attachments untouched when the form passes nil (undecodable legacy media); the incremental `updateWalletBalance`/`updateTotal`/`updateCCExpense` helpers were removed as dead code; UI-test launch hooks and seeding are wrapped in `#if DEBUG`; UI tests now drive save via the `SaveTransactionButton` identifier.
- Decisions (what, why, owner approval if required): requested by the maintainer after code review ("fix all findings"). One totals rule now serves create and update; opening funding is excluded from the "Total Income" display to match legacy create semantics and PRD FR-07 funding treatment.
- Verification (exact commands, actual result, skipped checks and reason): `xcodebuild ... test` (iPhone 18 Pro, iOS 27.2) → `TEST SUCCEEDED`, 22 tests 0 failures (19 unit/integration incl. `testNilAttachmentsPreserveExistingAttachments`, 3 UI); `xcodebuild -configuration Release -destination 'generic/platform=iOS Simulator' build` → `BUILD SUCCEEDED`, confirming the DEBUG-gated hooks compile out. Not run: device/signing validation, manual VoiceOver/Dynamic Type pass.
- Remaining work / known regressions: none introduced. Pre-existing roadmap items remain: name-based `deleteTransaction` (T1.4/T1.5), Double money in the adapter (T1.4), nil-date grouping (T1.3/T2.4), T0.3 fixture gaps.
- Blockers / dependencies: none.
- Next action (task ID and first concrete step): T0.2 — legacy flow audit as before; add a Release build check to T5.1 CI.

## Template for the next session (copy into session log)

```markdown
### YYYY-MM-DD | SNNN | Short objective
- Branch / starting commit:
- Task IDs / acceptance criteria:
- Completed changes (paths and behavior):
- Decisions (what, why, owner approval if required):
- Verification (exact commands, actual result, skipped checks and reason):
- Remaining work / known regressions:
- Blockers / dependencies:
- Next action (task ID and first concrete step):
```

## Maintenance rules

- Replace current state with the latest verified snapshot each session; retain recent concise session entries and durable decisions. Archive or summarize older entries once the log grows; preserve unresolved risks and references.
- Record completed task IDs only if TASKS is checked with evidence. Include failures and skipped validation honestly. Do not store full command output, personal transaction records, screenshots, location data, secrets or receipt content.
- If code and docs disagree, inspect source and current requirements; resolve discrepancies through owner-approved decisions rather than silently accepting stale memory.
- Record new decisions in the relevant canonical document and summarize here. Do not duplicate long code snippets or speculate about future work as completed.
