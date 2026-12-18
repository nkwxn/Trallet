# CI and local reproducibility

## Workflow (`.github/workflows/ci.yml`)

Triggers: `push` to `main`, `pull_request` targeting `main`, and manual
`workflow_dispatch`. The job runs on GitHub-hosted `macos-26` (arm64, macOS 26.7
image) with:

- `permissions: contents: read` only;
- a per-ref `concurrency` group that cancels superseded runs;
- a 45-minute job timeout;
- a pinned toolchain: workflow-level `env: XCODE_VERSION: "26.6"` (the
  `macos-26` image ships Xcode 26.0.1–26.6, default 26.6; update the pin
  deliberately when the runner image retires this version, or switch the
  runner label to `xcode-27` to use Xcode 27);
- no signing identities, provisioning profiles, secrets or production
  credentials (`CODE_SIGNING_ALLOWED=NO`).

Steps: checkout; "Select Xcode and discover simulator" (`Scripts/ci.sh env`,
logged to `build/ci-results/step-setup.log`); Debug build (`step-build.log`);
unit/integration tests (`step-unit.log`); UI smoke tests (`step-ui-smoke.log`);
environment summary (selected Xcode/DEVELOPER_DIR, macOS, device/UDID/runtime
into `environment.txt` and `$GITHUB_STEP_SUMMARY`); artifact upload
(`actions/upload-artifact@v4`, `if: always()`, `build/ci-results/**` — includes
all `.xcresult` bundles, sanitized logs, destination/environment); explicit
failure step (build/test failures already exit non-zero because Actions runs
`bash -e -o pipefail`).

## Script (`Scripts/ci.sh`)

Modes: `env` (toolchain + simulator selection only, used by CI setup), `build`,
`release`, `unit`, `ui-smoke`, `ui-full`, `all`.

- **Xcode selection:** if `XCODE_VERSION` is set, resolves an installed Xcode
  whose `xcodebuild -version` matches exactly and fails with the installed list
  if absent. Otherwise uses `DEVELOPER_DIR`, otherwise the highest installed
  `/Applications/Xcode*.app` with major >= 18. Logs `DEVELOPER_DIR` and the
  `xcodebuild -version` output. Writes `DEVELOPER_DIR` to `$GITHUB_ENV` when
  running in Actions so every later step uses the same toolchain. Version
  parsing is pure bash (no early-exit pipelines) to avoid `pipefail` SIGPIPE.
- **Simulator discovery:** reads `xcrun simctl list devices available -j`,
  selects an available iPhone on an iOS 18+ runtime (preferring standard
  numbered iPhone models), records device/UDID/runtime in
  `build/ci-results/destination.txt`, boots it, and exports the values to
  `$GITHUB_ENV`. No simulator UUID is hardcoded.
- **Artifacts:** each xcodebuild run writes `build/ci-results/<label>.xcresult`
  and a log with `/Users/...` and `/Volumes/...` prefixes redacted. Failures
  propagate as non-zero exit codes; nothing is skipped or retried.
- **UI smoke subset:** Legacy empty-state/tab + cash expense, Phase2 floating
  add form, Phase3 profile + budget journey, Phase4 insights + CSV export.
  Complete UI regression (`ui-full`) remains a separate local/long command.

## Remote run history

| Run | Head | Trigger | Result |
|---|---|---|---|
| [50062678738](https://github.com/nkwxn/Trallet/actions/runs/50062678738) | `7af0891` | `workflow_dispatch` | **Failed** at "Select Xcode and discover simulator" (~1 s; job `154337312747`, label `macos-26`). No step log was retained because logging only started inside `run_xcodebuild`. Root cause: early-exit `awk` pipeline under `set -o pipefail` in `select_xcode` could SIGPIPE `xcodebuild` (fixed in S020; see D5-5). |

The S020 fixes (robust Xcode probe, exact pin, `$GITHUB_ENV` sharing, step-level
logs, push trigger) are uncommitted in the working tree and have not yet run
remotely. **T5.1 closure requires:** maintainer commit/push (or PR) of the
current changes → a green CI run on that commit → record run URL, SHA, selected
Xcode version, simulator device/UDID/runtime and artifact names in
`Reports/PHASE5_REPORT.md`. `gh` is not authenticated in the local environment;
public REST API exposes run/job/artifact status, but downloading logs/artifacts
needs `gh auth login` in the maintainer's environment.

## Local reproduction

Run from the repository root:

```sh
bash -n Scripts/ci.sh
xcodebuild -list -project Trallet.xcodeproj
xcodebuild -showdestinations -project Trallet.xcodeproj -scheme Trallet

# Full CI equivalent (Debug build + unit tests + UI smoke subset)
Scripts/ci.sh all

# Individual stages
Scripts/ci.sh env
Scripts/ci.sh build
Scripts/ci.sh release
Scripts/ci.sh unit
Scripts/ci.sh ui-smoke
Scripts/ci.sh ui-full

# Equivalent pinned configuration (as CI)
XCODE_VERSION=27.3 MINIMUM_XCODE_MAJOR=18 Scripts/ci.sh env

# Direct invocation against a discovered simulator
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  CODE_SIGNING_ALLOWED=NO test -only-testing:TralletTests
```

Artifacts are written under `build/ci-results/` (Git-ignored). Rebuild after a
String Catalog edits the source: Xcode writes extracted keys into
`Localizable.xcstrings` during the first build and compiles them on the next
build (see `LocalizationTests`).

## Latest local verification (2026-12-17, Xcode 27.3, iPhone 17 simulator iOS 27.3)

- `Scripts/ci.sh build` / `release` → `BUILD SUCCEEDED` (re-run at final validation).
- `Scripts/ci.sh unit` → **282 tests, 0 failures**.
- `Scripts/ci.sh ui-smoke` → 7 tests (re-run at final validation).
- Full UI suite executed by class; totals in `Reports/PHASE5_REPORT.md`.
