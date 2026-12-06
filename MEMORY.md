# Trallet | Session Continuity

Purpose: concise, factual repository memory shared by Codex, Claude Code and future contributors. Read at session start and update before session end, including incomplete sessions. This is not the source of truth for code, scope or task completion. AGENTS defines behavior; PRD defines scope; ARCHITECTURE and DESIGN define contracts; TASKS tracks evidence.

## Current state (2026-12-06)

- Repository: https://github.com/nkwxn/Trallet, default branch main. Local `main` at `872e4ef` includes the T1.5b work from `9234f84`; the Phase 0 audit/test work is uncommitted on top. Published `main` at `74548e4` includes the `.kilo/` cleanup. The branches have diverged.
- Initial app: Swift/UIKit storyboards/XIB, SwiftUI TabContainerView, existing wallet wrapper, Core Data Wallet/Transaction, placeholder Analysis and Profile tabs. App target iOS 18.0, Swift 5 language mode. TralletTests/TralletUITests and a shared (tracked) `Trallet` scheme exist. Existing app originated as an Apple Developer Academy Nano Challenge project.
- Current phase: Phase 0 complete (2026-12-06): T0.1–T0.4 and T1.5b done with evidence in TASKS. Next task: T1.1 Money and currency metadata (Phase 1).
- Documentation status: root planning docs plus `.kilo/plans/`, `PHASE0_AUDIT.md` (T0.2/T0.4 matrix and defect register), and ARCHITECTURE §10–§11 (testing architecture, verified legacy semantics). DESIGN verified accurate against asset JSONs. No commits made this session; authorized hygiene changes are staged.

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
| Repository hygiene remediations authorized | Maintainer authorized 2026-12-06: track shared scheme, untrack tracked `xcuserdata`, add `PrivacyInfo.xcprivacy` (UserDefaults CA92.1). Test hooks remain `#if DEBUG` only. |

## Risks and open decisions

- T0.1 resolved 2026-12-06: Xcode 27.2 (27B52) on macOS 27.2.1; iPhone 18 Pro simulator (iOS 27.2); clean build and clean rebuild succeeded, 0 errors, 6 warnings. Evidence in TASKS.
- Resolved 2026-12-06: shared `Trallet` scheme and TralletTests/TralletUITests exist, fixtures complete (missing dates, malformed legacy rows), 43 tests pass. Scheme is now tracked via a `.gitignore` exception.
- T0.2 confirmed: verify exact legacy card currency denomination and never infer rates. Update reconciliation is fixed (T1.5b). Confirmed defects for T1.x: delete lookup matches transactions by wallet name and deletes by array position (T1.4/T1.5); a legacy nil `transDateTime` crashes grouped history reads (T1.3/T1.5); wallet "edit" presents the create flow and crashes after duplicating (T2.5/T1.5); no per-transaction delete UI (T1.5). Money arithmetic remains Double inside the transitional adapter until T1.4.
- T0.4 resolved with open owner actions: FX credential embedded at `MoneyConversionCell.swift:123` (value never recorded) and present since original history — owner must rotate/revoke at the provider; T1.8 removes the call; no history rewrite. Privacy manifest added. Card asset name contains U+0010 and is referenced by `Main.storyboard` via base64 (T2.1). Permission-string typo and legacy `armv7` capability (T2.2). 41 debug prints incl. financial/user data (T1.6). No explicit store protection class or backup exclusion (T1.6).
- Git: local `main` and `origin/main` diverged with rebased duplicates; reconcile/push is a maintainer action. Phase 0 changes are uncommitted.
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

### 2026-12-06 | S005 | Ignore local Kilo plans

- Repository housekeeping outside the roadmap. Verified that local and published `main` track no `.kilo` files and that Git ignores both plans on disk. The push included only `.gitignore` and the tracked plan deletion. App build and tests skipped for this Git-only change.

### 2026-12-06 | S006 | Phase 0 completion (T0.2 audit, T0.3 test infrastructure, T0.4 audits)

- Branch / starting commit: main `872e4ef` (T1.5b committed in `9234f84`); Phase 0 changes uncommitted; the maintainer's uncommitted S005 MEMORY entry was preserved. No remote Git operations.
- Task IDs / acceptance criteria: T0.1 re-validated; T0.2 audit matrix with reproducible regression evidence; T0.3 complete fixtures and suites; T0.4 sanitized asset/privacy/FX/hygiene findings with authorized remediations.
- Completed changes (paths and behavior): `PHASE0_AUDIT.md` (matrix W-01–W-11, T-01–T-18, defect register, limitations); `TralletTests/TestSupport.swift` extended with `LegacyWalletFixture` (domestic/overseas, identical-name pair, opening/top-up/cash/card, custom category, notes, synthetic image/location, missing date, malformed method and undecodable attachment); new `TralletTests/LegacyFixturesAndModelTests.swift` and `TralletUITests/LegacyFlowUITests.swift` wired into pbxproj; accessibility identifiers only (`NewWalletController` cells, `MoneyConversionCell`/`AmountMoneyCell`/`SwitchCell` fields, transaction form rows/notes, wallet-detail and list bar buttons, wallet-status labels); DEBUG-only `-uitest-seed-audit` seed; `.gitignore` exception for the shared scheme; staged `git rm --cached` of `xcschememanagement.plist`; `PrivacyInfo.xcprivacy` + pbxproj resource; ARCHITECTURE §10–§11; TASKS T0.2–T0.4 evidence; MEMORY S006.
- Decisions (what, why, owner approval if required): infrastructure completed before the audit so runtime evidence is automated; FX live call, receipts, location, date picker, thumbnail palette and custom-category commit remain manual (network/credential avoidance; XCUITest keyboard tap swallowing); audit defects are recorded and mapped, not fixed, per Phase 0 scope; the three hygiene remediations were explicitly authorized by the maintainer.
- Verification (exact commands, actual result, skipped checks and reason): preflight `xcodebuild ... test` → 22 pass; final `xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=55B0ACB5-7790-4CEC-B155-FF19D15E4B09' CODE_SIGNING_ALLOWED=NO test` → `TEST SUCCEEDED`, 43 tests 0 failures (29 unit/integration incl. SQLite reopen of the full legacy fixture; 14 UI journeys incl. launch/tabs/wallet create/delete/transaction create/notes/grouping/relaunch); `xcodebuild -configuration Release -destination 'generic/platform=iOS Simulator' build` → `BUILD SUCCEEDED`; `PrivacyInfo.xcprivacy` present in the built bundle; `git ls-files "*xcuserdata*"` empty. A missing-date fixture test crashed the runner once (index-out-of-range) and was replaced by a safe representability test; the crash is recorded as defect D-01.
- Remaining work / known regressions: no app behavior changed by this session except authorized hygiene files. Manual verifications outstanding: live FX/international creation, receipt capture, location search, date picker, thumbnail palette, custom-category Done commit, wallet-edit duplicate/crash reproduction. Owner actions: rotate/revoke the embedded FX credential; reconcile local/published `main` divergence.
- Blockers / dependencies: none for Phase 0 exit criteria; the listed manual rows are recorded as Blocked, not Pass. No production data accessed; all runtime checks used isolated temporary stores.
- Phase 0 exit status: complete — T0.1 evidence valid, audit complete, defects mapped to roadmap tasks, test infrastructure and fixtures passing, asset/permission/FX/hygiene audits recorded, security risk has explicit remediation (`T1.8` + owner rotation), no production data modified.
- Next action (task ID and first concrete step): T1.1 — define `Money`/currency metadata types (Int64 minor units, immutable scale) with tests before touching the ledger.

### 2026-12-06 | S007 | T2.3a wallet icon emoji input + wallet metadata edit pre-fill (user-reported defects)

- Branch / starting commit: main `872e4ef` with S006 uncommitted; S007 changes uncommitted on top. No remote Git operations.
- Task IDs / acceptance criteria: T2.3a (early slice of T2.3) — emoji accepted by the icon field; update screen pre-fills name/emoji; edit save updates in place without duplicate or crash; create flow unaffected; regression tests.
- Completed changes (paths and behavior): `WalletThumbnailController.swift` — replaced the `shouldChangeCharactersIn` filter with pure `WalletIconInput.acceptedIcon(currentText:range:replacement:)` (candidate string via `NSString.replacingCharacters`, no mid-callback `textField.text` mutation; icon rule: exactly one emoji or ≤2 non-emoji chars, never a mix; a valid new icon replaces an emoji already set — legacy `removeLast()` intent preserved safely). `NewWalletController.swift` — added `editWallet: Wallet?` + `prevDelegate`; seeded `walletName`/`thumbTxt`/`thumbBG` in `viewDidLoad` (removed the `viewDidAppear` reset that wiped icon/edit values on every re-appearance); `cellForRowAt` header row now populates name/label/background from state; `changeThumb` writes state first and updates the cell via `cellForRow(at:)` (no `visibleCells[0]` force-cast); Done branches to `CoreDataHelper.updateWalletInfo` in edit mode (name/thumbnail only) and refreshes via `PreviousPageDelegate.reloadTable`. `WalletDetailController.swift` — `updateWallet` segue passes `editWallet = cdWallet` and `prevDelegate`. `NewWalletHeaderCell.swift` — name delegate predicts post-edit text with `range` (deletions no longer desync stored name). `CoreDataHelper.swift` — implemented `updateWalletInfo(_:name:thumbText:thumbBackground:)` (one save, rollback on failure via `save()`, object identity, no money math). New `TralletTests/WalletIconInputTests.swift` (10 cases) wired into pbxproj; two new UI tests in `LegacyFlowUITests` (`testUpdateWalletScreenShowsExistingNameAndThumbnail`, `testUpdateWalletNameSavesInPlaceWithoutDuplicating`).
- Decisions (what, why, owner approval if required): icon policy is the coherent reading of the old `isSingleEmoji ? 1 : 2` limit (one emoji XOR ≤2 chars) with replacement semantics; edit mode intentionally updates name/thumbnail only — the shared form's currency/amount rows remain display-only for now (balancing those would be ledger work in T1.5/T2.3 and must not be a side effect here); `updateWalletInfo` replaces the empty stub of the same name; edit save runs before dismiss and surfaces an alert on failure (create path's dismiss-then-create behavior left untouched).
- Verification (exact commands, actual result, skipped checks and reason): `xcodebuild ... build-for-testing` → `TEST BUILD SUCCEEDED`; `xcodebuild ... test` (iPhone 18 Pro UDID `55B0ACB5-7790-4CEC-B155-FF19D15E4B09`) → 48 tests, 47 pass: TralletTests 33/33 incl. new `WalletIconInputTests` 10/10; TransactionEditUITests 3/3; LegacyFlowUITests 11/12 incl. both new wallet tests. Failure: `testCustomCategoryAlertPresentsAndCancels` (pre-existing flow, untouched files). Full XCUITest log shows the default alert-interruption monitor dismissing "Enter Category" itself at t=18.99s before the test's own Cancel tap resolves at t=21.37s, after which the alert query throws; consistent with the T-07 documented alert/keyboard harness limitation, not with any changed code path (wallet-only changes). Not run: device/signing validation, manual emoji typing on device, VoiceOver/Dynamic Type pass.
- Remaining work / known regressions: none introduced. `testCustomCategoryAlertPresentsAndCancels` is flaky-to-failing in this environment (interruption-monitor race) — track under T2.x/T-07 hardening (make `tapAlertButton` tolerate monitor-handled dismissal). Manual still outstanding: physical emoji keyboard check (unit tests cover the validation rule; XCUITest cannot type emoji), thumbnail palette (W-07). Update-screen currency/amount rows are not editable-by-design in edit mode yet (T2.3 full metadata scope).
- Blockers / dependencies: none.
- Next action (task ID and first concrete step): T2.3 remainder — archive/restore/confirmed delete and lock-accounting-currency acceptance; or continue T1.1 money types as previously queued.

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
