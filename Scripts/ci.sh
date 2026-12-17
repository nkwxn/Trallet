#!/bin/bash
# Reproducible local/CI build and test driver for Trallet.
#
# Usage:
#   Scripts/ci.sh build       Debug simulator build
#   Scripts/ci.sh release     Release simulator build
#   Scripts/ci.sh unit        Unit/integration tests
#   Scripts/ci.sh ui-smoke    Pull-request UI smoke subset
#   Scripts/ci.sh ui-full     Complete UI regression suite (local, long)
#   Scripts/ci.sh all         build + unit + ui-smoke (matches CI)
#
# Environment:
#   DEVELOPER_DIR      Optional developer directory; otherwise the highest
#                      installed /Applications/Xcode*.app with major >= 18 is
#                      selected and logged.
#   MINIMUM_XCODE_MAJOR  Minimum Xcode major version (default 18).
#   SIMULATOR_NAME     Optional simulator device name filter (e.g. "iPhone 17").
#   RESULT_DIR         Artifact directory (default build/ci-results).
#   DERIVED_DATA       Derived data path (default build/DerivedData-ci).
#
# The script never suppresses failures: build or test errors exit non-zero.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROJECT="Trallet.xcodeproj"
SCHEME="Trallet"
RESULT_DIR="${RESULT_DIR:-$ROOT/build/ci-results}"
DERIVED_DATA="${DERIVED_DATA:-$ROOT/build/DerivedData-ci}"
MINIMUM_XCODE_MAJOR="${MINIMUM_XCODE_MAJOR:-18}"
MODE="${1:-all}"

mkdir -p "$RESULT_DIR" "$DERIVED_DATA"

log() { printf '==> %s\n' "$*"; }

select_xcode() {
    if [[ -n "${DEVELOPER_DIR:-}" ]]; then
        export DEVELOPER_DIR
        log "Using DEVELOPER_DIR=$DEVELOPER_DIR"
        xcodebuild -version
        return
    fi
    local best_path="" best_version=""
    for candidate in /Applications/Xcode*.app; do
        [[ -d "$candidate" ]] || continue
        local version
        version="$("$candidate/Contents/Developer/usr/bin/xcodebuild" -version 2>/dev/null | awk '/^Xcode /{print $2; exit}')"
        [[ -n "$version" ]] || continue
        local major="${version%%.*}"
        [[ "$major" -ge "$MINIMUM_XCODE_MAJOR" ]] || continue
        if [[ -z "$best_version" ]] || [[ "$(printf '%s\n%s\n' "$best_version" "$version" | sort -V | tail -1)" == "$version" ]]; then
            best_version="$version"
            best_path="$candidate/Contents/Developer"
        fi
    done
    if [[ -z "$best_path" ]]; then
        echo "error: no installed Xcode with major version >= $MINIMUM_XCODE_MAJOR found" >&2
        ls -d /Applications/Xcode*.app 2>/dev/null || true
        exit 1
    fi
    export DEVELOPER_DIR="$best_path"
    log "Selected DEVELOPER_DIR=$DEVELOPER_DIR"
    xcodebuild -version
    unset APP
}

select_simulator() {
    local json
    json="$(xcrun simctl list devices available -j)"
    local selection
    selection="$(SIMULATOR_JSON="$json" SIMULATOR_NAME="${SIMULATOR_NAME:-}" python3 - <<'PY'
import json, os, re, sys
data = json.loads(os.environ["SIMULATOR_JSON"])
preferred = os.environ.get("SIMULATOR_NAME", "").strip()
candidates = []
for runtime, devices in data.get("devices", {}).items():
    match = re.search(r"iOS-(\d+)-(\d+)", runtime)
    if not match:
        continue
    major, minor = int(match.group(1)), int(match.group(2))
    if major < 18:
        continue
    for device in devices:
        if not device.get("isAvailable"):
            continue
        name = device.get("name", "")
        if "iPhone" not in name:
            continue
        if preferred and preferred not in name:
            continue
        # Prefer standard iPhone models over SE/Pro Max edge cases.
        score = 0
        model = name.replace("iPhone ", "")
        plain_number = bool(re.fullmatch(r"\d+", model))
        if plain_number:
            score += 10
        elif "Pro" in model or "Pro Max" in model:
            score += 6
        if model not in {"Duo", "Air"} and not model.endswith("e"):
            score += 2
        candidates.append((major, minor, score, name, device.get("udid", "")))
if not candidates:
    sys.exit("no available iPhone simulator with iOS 18 or newer")
candidates.sort(reverse=True)
major, minor, _, name, udid = candidates[0]
print(f"{udid}\t{name}\tiOS {major}.{minor}")
PY
)"
    if [[ -z "$selection" ]]; then
        echo "error: simulator discovery failed" >&2
        exit 1
    fi
    IFS=$'\t' read -r SIMULATOR_UDID SIMULATOR_DEVICE SIMULATOR_RUNTIME <<<"$selection"
    export SIMULATOR_UDID SIMULATOR_DEVICE SIMULATOR_RUNTIME
    log "Selected simulator: $SIMULATOR_DEVICE ($SIMULATOR_UDID), $SIMULATOR_RUNTIME"
    xcrun simctl boot "$SIMULATOR_UDID" >/dev/null 2>&1 || true
    xcrun simctl bootstatus "$SIMULATOR_UDID" -b >/dev/null 2>&1 || true
    echo "Device: $SIMULATOR_DEVICE | UDID: $SIMULATOR_UDID | Runtime: $SIMULATOR_RUNTIME" > "$RESULT_DIR/destination.txt"
    DESTINATION="platform=iOS Simulator,id=${SIMULATOR_UDID}"
}

run_xcodebuild() {
    local label="$1"; shift
    local logfile="$RESULT_DIR/${label}.log"
    local result="$RESULT_DIR/${label}.xcresult"
    rm -rf "$result"
    log "Running: $label"
    set +e
    xcodebuild "$@" \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -derivedDataPath "$DERIVED_DATA" \
        CODE_SIGNING_ALLOWED=NO \
        -resultBundlePath "$result" 2>&1 | tee "$logfile"
    local status=${PIPESTATUS[0]}
    set -e
    # Sanitize absolute host paths and any accidental secrets from retained logs.
    sed -i '' -E 's#/Users/[^/ ]+#/Users/<redacted>#g; s#/Volumes/[^ ]+#/Volumes/<redacted>#g' "$logfile" 2>/dev/null || \
        sed -i -E 's#/Users/[^/ ]+#/Users/<redacted>#g; s#/Volumes/[^ ]+#/Volumes/<redacted>#g' "$logfile" || true
    if [[ $status -ne 0 ]]; then
        echo "error: $label failed (exit $status)" >&2
        return "$status"
    fi
}


# UI smoke subset: one journey per core area, deterministic and cargo-cult free.
UI_SMOKE_TESTS=(
    "TralletUITests/LegacyFlowUITests/testEmptyStateAndTabNavigation"
    "TralletUITests/LegacyFlowUITests/testCashExpenseCreationUpdatesHistoryAndBalance"
    "TralletUITests/Phase2UITests/testFloatingAddButtonOpensTransactionForm"
    "TralletUITests/Phase3UITests/testProfileShowsLocalSettingsSections"
    "TralletUITests/Phase3UITests/testBudgetCreateEditAndRemoveJourney"
    "TralletUITests/Phase4UITests/testInsightsShowsAcceptanceValuesAndReturnsToWalletDetail"
    "TralletUITests/Phase4UITests/testExportCSVExplainsContentsAndPresentsNativeShareSheet"
)

select_xcode

case "$MODE" in
    build)
        select_simulator
        run_xcodebuild "debug-build" -configuration Debug -destination 'generic/platform=iOS Simulator' build
        ;;
    release)
        select_simulator
        run_xcodebuild "release-build" -configuration Release -destination 'generic/platform=iOS Simulator' build
        ;;
    unit)
        select_simulator
        run_xcodebuild "unit-tests" -destination "$DESTINATION" test -only-testing:TralletTests
        ;;
    ui-smoke)
        select_simulator
        args=()
        for test in "${UI_SMOKE_TESTS[@]}"; do args+=("-only-testing:$test"); done
        run_xcodebuild "ui-smoke" -destination "$DESTINATION" test "${args[@]}"
        ;;
    ui-full)
        select_simulator
        run_xcodebuild "ui-full" -destination "$DESTINATION" test -only-testing:TralletUITests
        ;;
    all)
        select_simulator
        run_xcodebuild "debug-build" -configuration Debug -destination 'generic/platform=iOS Simulator' build
        run_xcodebuild "unit-tests" -destination "$DESTINATION" test -only-testing:TralletTests
        args=()
        for test in "${UI_SMOKE_TESTS[@]}"; do args+=("-only-testing:$test"); done
        run_xcodebuild "ui-smoke" -destination "$DESTINATION" test "${args[@]}"
        ;;
    *)
        echo "usage: Scripts/ci.sh {build|release|unit|ui-smoke|ui-full|all}" >&2
        exit 2
        ;;
esac

log "Completed: $MODE"
