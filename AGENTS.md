# Trallet | Agent Instructions

## 1. Mission and scope

Build Trallet into a reliable, privacy-conscious, offline-first iOS travel expense tracker. Preserve existing user data and working UIKit features. Ship incremental, testable improvements instead of a rewrite. The product owner is the repository maintainer.

## 2. Required reading

At the start of every session, read this file and `MEMORY.md`, then read the relevant sections of `PRD.md`, `ARCHITECTURE.md`, `DESIGN.md`, `PHASES.md`, and `TASKS.md`. Check `git status --short`, the active branch, and the actual source before making assumptions. `CLAUDE.md` is a Claude-specific entry point, not a competing rulebook.

Authority: explicit maintainer instructions, then this file's engineering rules, then PRD (scope), ARCHITECTURE (technical contracts), DESIGN (UI), PHASES (sequence), TASKS (implementation), MEMORY (historical context). Treat source code as evidence of the current implementation, not automatic authority over target requirements. If documents conflict, report the conflict and resolve it before making risky changes. Do not silently alter product scope.

## 3. Platform and implementation rules

- Keep the existing `Trallet.xcodeproj`, app target, bundle identifier and UIKit lifecycle. Minimum deployment target: iOS 18.0 unless the maintainer approves a change. The app target currently uses Swift 5 language mode; do not silently switch to Swift 6.
- Existing UIKit controllers, storyboards, XIBs and custom views stay UIKit. Bug fixes and modest enhancements in those screens should use UIKit. Do not convert entire screens as a side effect of another task.
- Write new screens and standalone new feature UI in SwiftUI. Use `UIHostingController` when presenting SwiftUI from UIKit; use `UIViewControllerRepresentable` for existing UIKit in SwiftUI. Preserve one navigation owner per flow. Reuse the existing tab container and wallet wrapper.
- New non-UI logic belongs in shared Foundation-based domain, data or service code, not in either UI framework. Use the MVVM/repository boundaries described in ARCHITECTURE. Keep dependency injection explicit and avoid new global singletons.
- Use native Apple frameworks first. Do not add third-party packages, paid APIs, analytics SDKs, backend infrastructure, authentication, or a second database without approval. Inspect existing dependencies before changing them.
- Do not install global tools, change signing settings, edit unrelated project settings or upgrade the deployment target without approval. Add files to the correct target and verify project references.
- Use structured concurrency where appropriate, `@MainActor` for UI state, and Core Data context queues correctly. Never transfer live managed objects across context queues.

## 4. Data integrity and privacy (mandatory)

- Never introduce floating-point money arithmetic. New money values use integer minor units and currency codes; use Decimal for exchange and rounding. Only the temporary legacy adapter handles Double.
- One shared ledger write path must serve UIKit and SwiftUI. Validate inputs, reconcile changes atomically, save once, roll back on failure, and surface a recoverable error. Do not update cached totals independently of their source transactions.
- Opening balances and top-ups are funding, not expenses. Separate cash balance, card spending, trip spend and budget remaining. Do not sum unrelated currencies. Follow the immutable rate snapshot rules in ARCHITECTURE.
- Identify records by persistent UUID or Core Data object ID, never array positions or wallet names at the mutation boundary. Protect duplicate submissions and destructive actions.
- Never delete, reset, overwrite or reseed a real store to repair a migration. Preserve legacy attachments, location information and custom categories. Stop and report ambiguous financial data instead of inventing values.
- Never expose personal transactions, receipt images, locations, secrets, credentials or full financial records in logs, test fixtures, screenshots, prompts, source control or MEMORY. Audit legacy FX credential handling; do not ship a privileged API key in the client.
- Request camera, photo and location access only during relevant actions. Manual entry must work when permission is denied or the device is offline.

## 5. UI and code quality

- Follow DESIGN tokens and use existing named assets. No scattered hardcoded brand colors. Support light/dark appearance, Dynamic Type, VoiceOver, reduced motion, localization, and safe areas.
- Use Swift naming conventions, small focused types, explicit access control, predictable errors and descriptive test names. Avoid new force unwraps/casts, `fatalError` in production paths, and unused abstractions.
- Do not calculate money in views or view controllers. Keep formatting separate from arithmetic. Use locale-aware currency and date formatting.
- Prefer a minimal diff. Do not reformat unrelated source or remove existing behavior without a documented decision. Do not edit generated managed-object classes unless the generation strategy is deliberately changed.

## 6. Session workflow

1. Read the required documents and inspect the repository. Preserve existing uncommitted work.
2. Select an unblocked task ID in TASKS and state the acceptance criteria, affected files and validation plan. If scope is broad, work in small vertical slices.
3. Reproduce the existing issue or establish a baseline. Add regression tests for money, migrations, deletes and other critical behavior.
4. Implement the smallest complete solution, including loading/empty/error states and accessibility where applicable.
5. Discover build settings and simulator destinations; run relevant tests. Review the diff and check for unintended changes.
6. Update TASKS only with evidence. Update MEMORY at session end, including unsuccessful or interrupted sessions. Update the other documents if a maintainer-approved decision changes their contract.
7. Report task IDs, files changed, actual test results, blockers, risks and the next task. Do not claim a build, test or UI check passed if it was not run.

## 7. Build and test commands

Run from repository root on a Mac with the selected Xcode installed. Discover the real scheme and destination rather than inventing a device name.

```sh
xcodebuild -list -project Trallet.xcodeproj
xcodebuild -showdestinations -project Trallet.xcodeproj -scheme Trallet
xcodebuild -showBuildSettings -project Trallet.xcodeproj -scheme Trallet
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
# After test targets are created; substitute a destination ID from -showdestinations:
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<SIMULATOR_UDID>' test
```

Use an isolated in-memory store for fast unit tests and temporary SQLite stores for migration/relaunch tests. Use synthetic fixtures. If Xcode or the simulator is unavailable, perform only meaningful static checks and record the missing validation.

## 8. Git and definition of done

Do not commit, push, merge, publish, change remote branches or modify existing user changes without permission. Never force-push or run destructive Git commands to clean a working tree. Prefer a dedicated task branch and narrowly scoped commits when authorized.

A task is done when its acceptance criteria hold, the app builds, relevant automated tests pass, relevant UX is checked, no unapproved dependency or schema change occurs, and TASKS/MEMORY reflect the evidence. A documentation-only task does not require an app build; report it as not run. Unverified or blocked implementation tasks remain unchecked. Production release requires the release gates in PHASES and PRD.

Once you require to write a report, please refer to a folder named "Reports/" where all reports from previous phases are saved.