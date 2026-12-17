# CI and local reproducibility

## Workflow

`.github/workflows/ci.yml` runs on every pull request targeting `main` (and on
manual dispatch) on a GitHub-hosted `macos-26` runner with:

- `contents: read` permissions only;
- a per-branch concurrency group that cancels superseded runs;
- a 45-minute job timeout;
- no signing identities, provisioning profiles, secrets or production credentials.

The job executes `Scripts/ci.sh` in three steps (Debug simulator build, unit and
integration tests, then the pull-request UI smoke subset). Every xcodebuild
invocation writes a `.xcresult` bundle and a sanitized text log to
`build/ci-results/`. `actions/upload-artifact@v4` uploads the result bundles,
logs, selected destination, and recorded Xcode/macOS versions even when a step
fails. A failing build or test exits non-zero and fails the job and its status
check; no failing test is suppressed or retried automatically.

`Scripts/ci.sh` selects and logs the highest installed `/Applications/Xcode*.app`
with major version >= 18 (override with `DEVELOPER_DIR`), records
`xcodebuild -version`, discovers an available iPhone simulator with iOS 18 or
newer using `xcrun simctl list devices available -j`, records device/UDID/runtime
in `build/ci-results/destination.txt`, and boots it before testing. No simulator
UUID is hardcoded. Update `MINIMUM_XCODE_MAJOR` or `DEVELOPER_DIR` in the
workflow if the repository moves to a newer required Xcode.

## Commands to reproduce locally

Run from the repository root:

```sh
# Discover scheme and destinations
xcodebuild -list -project Trallet.xcodeproj
xcodebuild -showdestinations -project Trallet.xcodeproj -scheme Trallet

# Full CI equivalent (Debug build + unit tests + UI smoke subset)
Scripts/ci.sh all

# Individual stages
Scripts/ci.sh build
Scripts/ci.sh release
Scripts/ci.sh unit
Scripts/ci.sh ui-smoke

# Complete UI regression suite (local, long; not run on every pull request)
Scripts/ci.sh ui-full

# Direct equivalent for a discovered simulator
xcodebuild -project Trallet.xcodeproj -scheme Trallet \
  -destination 'platform=iOS Simulator,id=<UDID>' \
  CODE_SIGNING_ALLOWED=NO test -only-testing:TralletTests
```

Artifacts are written under `build/ci-results/` (ignored by Git). Test logs are
sanitized by replacing absolute `/Users/...` and `/Volumes/...` prefixes; review
result bundles before sharing beyond the repository. The UI smoke subset is
listed in `Scripts/ci.sh` and deliberately keeps the full 40+ journey UI suite
out of the per-pull-request path to control cost and simulator stability.

## Remote verification status

The workflow has been validated locally for YAML syntax and the local stages
were executed with the installed Xcode/simulator. A remote GitHub Actions run
requires the maintainer to commit and push the workflow; it remains pending.
