# T0.1 — Baseline Build Implementation Plan

Status: ready for review. Prepared in plan mode, 2026-12-06. No source or documentation files were modified during planning.

## 1. Objective and expected outcome

Execute TASKS.md **T0.1 (Baseline build, P0, no dependencies)**: discover the real scheme, app-target settings, simulator destinations and file references; produce a reproducible simulator build of the existing app on the installed Xcode; record command, OS, result and pre-existing warnings as regression evidence.

Additionally, reconcile the governance documents with a maintainer decision made during planning: the uncommitted "Analysis" tab in `TabContainerView.swift` is **approved scope**; PRD.md and DESIGN.md are amended to make it explicit instead of reverting the change (user decision, this session).

Expected outcome: app builds cleanly for an iOS 18 simulator twice (initial + clean rebuild) with zero unexplained failures; T0.1 checked in TASKS.md with an Evidence line; MEMORY.md session log updated; no application source, project-file or signing changes.

## 2. Verified context (cross-check, 2026-12-06)

- Branch `main` at `a3da161`; working tree contains the uncommitted Analysis-tab change to `Trallet/Features/Tab Container/TabContainerView.swift` plus 8 untracked planning docs. The uncommitted change must be preserved untouched.
- Project: single app target `Trallet`, bundle ID `com.nkwxn.Trallet`, `objectVersion = 50` (legacy format), target-level `IPHONEOS_DEPLOYMENT_TARGET = 18.0` (project-level default 13.4), `SWIFT_VERSION = 5.0`, `TARGETED_DEVICE_FAMILY = "1,2"`, `CODE_SIGN_STYLE = Automatic` with a development team. **No test targets, no shared scheme** (no `xcshareddata/xcschemes`; T0.3 adds one).
- Architecture claims in ARCHITECTURE.md §1 verified against source: `AppDelegate` fatalError paths, `SceneDelegate` installing `UIHostingController(TabContainerView())`, `CoreDataHelper` cached arrays / index mutations / name-matching delete / unreconciled totals, Double money, `parentWallet` Nullify without inverse, transformable attachments/location, `homeCurrency` in UserDefaults.
- `MoneyConversionCell.swift:123` embeds a live FX API credential (confirmed; **never reproduce the value in any log, doc or commit message**). Handling is owned by T0.4/T1.8, not T0.1.
- Storyboard identifier `TripWallets` exists (`Main.storyboard:17`), so the `as! TripWallets` force-cast at `TripWallets.swift:18` should succeed at launch.
- `xcodebuild` present at `/usr/bin/xcodebuild`; exact Xcode/macOS versions to be recorded during execution.

## 3. Step-by-step plan

### Step 1 — Documentation reconciliation (maintainer-approved)

Apply minimal edits; do not rewrite sections.

1. **PRD.md §3** (Existing baseline): change "a SwiftUI tab container with a placeholder Profile" to "a SwiftUI tab container with placeholder Analysis and Profile tabs".
2. **PRD.md §6** (UX and navigation): replace the first sentence "Keep Wallets and Profile as two tabs." with: "Keep three tabs: Wallets, Analysis and Profile. The Analysis tab is currently a placeholder; any future content is owner-defined, must be wallet-scoped (single accounting currency) and must reconcile with ledger totals." Keep the existing sentence "Do not add a global insights tab with mixed-currency totals." unchanged — the no-mixed-currency rule stays in force.
3. **DESIGN.md §7** first line: change "Keep existing two tabs: Wallets and Profile." to "Keep existing three tabs: Wallets, Analysis and Profile. Analysis is a SwiftUI placeholder; apply design tokens when its content is defined."
4. **MEMORY.md** standing decisions: add row "Analysis tab retained in tab container (maintainer decision 2026-12-06); PRD/DESIGN amended; tab content is owner-defined future scope; wallet-scoped, no mixed-currency aggregation."

### Step 2 — Environment and project discovery

Run from the repository root (repo path contains spaces — quote every path):

```sh
xcodebuild -version
sw_vers
xcodebuild -list -project Trallet.xcodeproj
```

Record: Xcode version, macOS version, schemes, targets. Expected: scheme `Trallet`, single app target. If no scheme is listed (no shared scheme exists yet), note it and proceed with the implicit scheme; if `-scheme Trallet` resolution fails, fall back to `xcodebuild -project Trallet.xcodeproj -target Trallet -sdk iphonesimulator CODE_SIGNING_ALLOWED=NO build`, record the scheme gap as a pre-existing finding for T0.3, and do not create a shared scheme in this task.

### Step 3 — Destination discovery

```sh
xcodebuild -showdestinations -project Trallet.xcodeproj -scheme Trallet
```

Select an iPhone simulator with an iOS 18+ runtime; record its name and UDID.

### Step 4 — Effective build settings capture

```sh
xcodebuild -showBuildSettings -project Trallet.xcodeproj -scheme Trallet
```

Record only the settings T0.1 names: deployment target (expect 18.0 at target level), Swift version (5.0), device family ("1,2"), bundle ID, objectVersion 50, signing style. Store the full output in a temp file outside the repo (see Step 5), summaries only in docs.

### Step 5 — Baseline build (reproducibility)

Write all full logs to a temp directory **outside the repository**, e.g. `/tmp/trallet-t01/`:

```sh
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO build | tee /tmp/trallet-t01/build-1.log
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO clean
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO build | tee /tmp/trallet-t01/build-2-clean.log
```

- Both builds must exit 0 for acceptance. Count distinct warnings per build (`grep -c "warning:" <log>`); record each distinct warning message once (deduplicated) in the evidence summary.
- Do not fix warnings, do not migrate the `objectVersion 50` project, do not touch signing settings, do not modify the FX credential (recorded under T0.4).
- Use the generic destination `'generic/platform=iOS Simulator'` only if no concrete UDID is available.

### Step 6 — Launch smoke check (recommended, non-blocking)

```sh
xcrun simctl boot <UDID>
xcrun simctl install <UDID> <path-to-built-.app>
xcrun simctl launch <UDID> com.nkwxn.Trallet
```

Confirm the process launches without immediate crash (validates the `TripWallets` storyboard force-cast and runtime asset lookup). If it crashes, capture the sanitized crash reason; a fresh simulator has no legacy store, so the AppDelegate fatalError path should not trigger. This is evidence gathering only — no fixes in T0.1.

### Step 7 — Evidence recording

1. **TASKS.md** — under T0.1 append: `Evidence: <xcodebuild commands, Xcode + macOS versions, destination name/UDID, build outcomes (initial + clean rebuild), warning count and distinct list, launch smoke result; commit: none (no commits authorized)>`. Tick `- [x]` **only if** acceptance (§8) fully holds; otherwise leave unchecked and record the blocker in MEMORY.md.
2. **MEMORY.md** — update "Current state" (phase progress, next task T0.2), add the session log entry using the repo template (commands, actual results, skipped checks, next action), keep the risk list current (remove the T0.1 risk line if satisfied).
3. Do not paste full logs, the FX credential value, or any user data into TASKS/MEMORY.

### Step 8 — Report

Report task ID, files changed, exact commands run with actual outcomes, warnings found, any pre-existing failures/blockers, and the next task (T0.2 legacy flow audit, which depends on T0.1). No commits unless the maintainer authorizes.

## 4. Files to create or modify

| File | Action |
|---|---|
| `PRD.md` | Edit §3 and §6 per Step 1 (maintainer-approved scope reconciliation) |
| `DESIGN.md` | Edit §7 first line per Step 1 |
| `TASKS.md` | Append T0.1 Evidence line; tick checkbox only on full acceptance |
| `MEMORY.md` | Standing decision row, current state, session log entry |
| `/tmp/trallet-t01/*.log` | Temp build logs outside the repo; never committed |
| Application source, `Trallet.xcodeproj`, `Info.plist`, assets | **Untouched** |

## 5. Dependencies and risks

- **Xcode toolchain**: if the installed Xcode cannot target iOS 18 / lacks an iOS 18 simulator runtime, T0.1 is blocked. Record `xcodebuild -version` and the failure, leave T0.1 unchecked, and propose remediation (Xcode selection/install is an owner action). Do not lower the deployment target (forbidden without approval).
- **No shared scheme**: expected gap; use implicit scheme or the `-target` fallback and record it for T0.3.
- **Uncommitted work**: the Analysis-tab change must survive the session byte-identical. Verify with `git status --short` and `git diff` before and after all steps; only the four doc files above may change.
- **Path with spaces** (`/Volumes/T7 Shield APFS/...`): quote all paths; run workdir-relative from the repo root.
- **Legacy project format** (`objectVersion 50`): may emit format warnings; migration is out of scope.
- **Signing**: always `CODE_SIGNING_ALLOWED=NO`; never alter team/bundle/signing settings.
- **Embedded FX credential**: present in source; belongs to T0.4 (audit + owner-controlled rotation) and T1.8 (remove network call). Not touched, never quoted.
- **Runtime crash risk in smoke check**: force casts and fatalError paths exist; any crash is recorded as pre-existing evidence, not fixed here.

## 6. Testing requirements

- No test targets exist yet (T0.3 creates `TralletTests`/`TralletUITests`); therefore no unit/integration/UI tests are runnable in T0.1.
- T0.1 validation is build-level: initial build, clean rebuild, warning inventory, optional launch smoke. "Reproducible" means both the initial and the clean rebuild succeed for the same recorded destination.
- Functional/regression testing of flows begins with T0.2 (manual audit) and T0.3 (fixtures + automated tests).

## 7. Acceptance criteria

From TASKS.md T0.1, all required to tick the checkbox:

1. Scheme, app-target settings, simulator destination, device family and file references discovered and recorded (exact command outputs summarized).
2. Reproducible simulator build: initial build **and** clean rebuild exit 0 on the recorded destination, or any failure is fully explained as pre-existing/environmental with an owner remediation path.
3. Command, OS, Xcode version, result and pre-existing warnings recorded in TASKS.md Evidence + MEMORY.md session log.
4. No application source, project, signing or asset changes; uncommitted Analysis tab preserved.
5. PRD.md/DESIGN.md/MEMORY.md reconciled with the Analysis-tab decision.

## 8. Verification commands

```sh
# Discovery
xcodebuild -version
sw_vers
xcodebuild -list -project Trallet.xcodeproj
xcodebuild -showdestinations -project Trallet.xcodeproj -scheme Trallet
xcodebuild -showBuildSettings -project Trallet.xcodeproj -scheme Trallet

# Baseline build (reproducibility)
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO clean
xcodebuild -project Trallet.xcodeproj -scheme Trallet -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGNING_ALLOWED=NO build

# Working-tree hygiene before/after
git status --short
git diff

# Optional launch smoke
xcrun simctl boot <UDID>
xcrun simctl install <UDID> <built .app path>
xcrun simctl launch <UDID> com.nkwxn.Trallet
```

## 9. Follow-ups surfaced during planning (not T0.1 work)

- Analysis-tab **content** is owner-defined future scope; define before any implementation, then update PHASES/TASKS.
- Info.plist audit items for T0.4: permission-string typos ("transaceion"), legacy `armv7` in `UIRequiredDeviceCapabilities`, broad `NSPhotoLibraryUsageDescription` (PHPicker normally requires none).
- T0.2 focus confirmed by commit `b51fa7b` ("TODO: Fix bugs related to update transaction"): legacy `updateTransaction` does not reconcile cached totals and `deleteTransaction(for wallet:)` deletes by name match with array mutation — reproduce both in the T0.2 audit.
- FX credential rotation is an owner-controlled action under T0.4; T1.8 removes the in-cell network call.

## 10. Out of scope for T0.1

No test-target creation, no scheme sharing (T0.3), no source fixes, no warning fixes, no project-format migration, no deployment-target or signing changes, no commits (unless the maintainer authorizes), no UI flow changes.
