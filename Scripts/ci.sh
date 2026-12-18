#!/bin/bash
# Reproducible local/CI build and test driver for Trallet.
#
# Usage:
#   Scripts/ci.sh env         Select Xcode + simulator and print environment
#   Scripts/ci.sh build       Debug simulator build
#   Scripts/ci.sh release     Release simulator build
#   Scripts/ci.sh unit        Unit/integration tests
#   Scripts/ci.sh ui-smoke    Pull-request UI smoke subset
#   Scripts/ci.sh ui-full     Complete UI regression suite (local, long)
#   Scripts/ci.sh all         build + unit + ui-smoke (matches CI)
#
# Environment:
#   XCODE_VERSION      Exact Xcode version to select (e.g. "26.6"). When set,
#                      the script fails if that version is not installed.
#                      CI pins this; local runs may leave it unset.
#   DEVELOPER_DIR      Explicit developer directory (used when XCODE_VERSION
#                      is unset).
#   MINIMUM_XCODE_MAJOR  Minimum Xcode major for fallback selection (default 18).
#   SIMULATOR_NAME     Optional simulator device name filter (e.g. "iPhone 17").
#   RESULT_DIR         Artifact directory (default build/ci-results).
#   DERIVED_DATA       Derived data path (default build/DerivedData-ci).
#
# When running under GitHub Actions (GITHUB_ENV set), the selected
# DEVELOPER_DIR is exported to subsequent steps so every step uses the same
# toolchain.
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

# Never let an unset global kill the script under set -u.
DEVELOPER_DIR="${DEVELOPER_DIR:-}"
XCODE_VERSION="${XCODE_VERSION:-}"

version_of_xcodebuild() {
    # $1: path to an xcodebuild binary. Pure-bash parsing avoids pipelines that
    # can SIGPIPE the tool under `set -o pipefail`.
    local output version_line version=""
    output="$("$1" -version 2>/dev/null || true)"
    while IFS= read -r version_line; do
        case "$version_line" in
            "Xcode "*)
                version="${version_line#Xcode }"
                break
                ;;
        esac
    done <<<"$output"
    printf '%s' "$version"
}

list_installed_xcodes() {
    local candidate
    for candidate in /Applications/Xcode*.app; do
        [[ -d "$candidate" ]] || continue
        printf '  %s (%s)\n' "$candidate" "$(version_of_xcodebuild "$candidate/Contents/Developer/usr/bin/xcodebuild")"
    done
}

export_github_variable() {
    # $1: NAME, $2: value
    if [[ -n "${GITHUB_ENV:-}" ]]; then
        printf '%s=%s\n' "$1" "$2" >> "$GITHUB_ENV"
    fi
}

select_xcode() {
    local selected=""

    if [[ -n "$XCODE_VERSION" ]]; then
        local candidate
        for candidate in /Applications/Xcode_"${XCODE_VERSION}"*.app /Applications/Xcode.app; do
            [[ -d "$candidate" ]] || continue
            if [[ "$(version_of_xcodebuild "$candidate/Contents/Developer/usr/bin/xcodebuild")" == "$XCODE_VERSION" ]]; then
                selected="$candidate/Contents/Developer"
                break
            fi
        done
        if [[ -z "$selected" ]]; then
            echo "error: XCODE_VERSION=$XCODE_VERSION is not installed. Installed Xcodes:" >&2
            list_installed_xcodes >&2
            exit 1
        fi
        export DEVELOPER_DIR="$selected"
        log "Selected pinned Xcode $XCODE_VERSION at $DEVELOPER_DIR"
    elif [[ -n "$DEVELOPER_DIR" ]]; then
        export DEVELOPER_DIR
        log "Using DEVELOPER_DIR=$DEVELOPER_DIR"
    else
        local best_path="" best_version=""
        local candidate version major
        for candidate in /Applications/Xcode*.app; do
            [[ -d "$candidate" ]] || continue
            version="$(version_of_xcodebuild "$candidate/Contents/Developer/usr/bin/xcodebuild")"
            [[ -n "$version" ]] || continue
            major="${version%%.*}"
            [[ "$major" =~ ^[0-9]+$ ]] || continue
            [[ "$major" -ge "$MINIMUM_XCODE_MAJOR" ]] || continue
            if [[ -z "$best_version" ]] || [[ "$(printf '%s\n%s\n' "$best_version" "$version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" == "$version" ]]; then
                best_version="$version"
                best_path="$candidate/Contents/Developer"
            fi
        done
        if [[ -z "$best_path" ]]; then
            echo "error: no installed Xcode with major version >= $MINIMUM_XCODE_MAJOR found" >&2
            list_installed_xcodes >&2
            exit 1
        fi
        export DEVELOPER_DIR="$best_path"
        log "Selected highest installed Xcode ($best_version) at $DEVELOPER_DIR"
    fi

    export_github_variable DEVELOPER_DIR "$DEVELOPER_DIR"
    xcodebuild -version
}

select_simulator() {
    local json selection
    json="$(xcrun simctl list devices available -j)"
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
        score = 0
        model = name.replace("iPhone ", "")
        if re.fullmatch(r"\d+", model):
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
    export_github_variable SIMULATOR_UDID "$SIMULATOR_UDID"
    export_github_variable SIMULATOR_DEVICE "$SIMULATOR_DEVICE"
    export_github_variable SIMULATOR_RUNTIME "$SIMULATOR_RUNTIME"
    DESTINATION="platform=iOS Simulator,id=${SIMULATOR_UDID}"
}

write_environment_summary() {
    local summary="$RESULT_DIR/environment.txt"
    {
        echo "Xcode: $(xcodebuild -version | tr '\n' ' ')"
        echo "DEVELOPER_DIR: ${DEVELOPER_DIR:-unset}"
        echo "Runner macOS: $(sw_vers -productVersion)"
        cat "$RESULT_DIR/destination.txt" 2>/dev/null || echo "Destination unavailable"
    } > "$summary"
    cat "$summary"
    if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
        {
            echo '### Trallet CI environment'
            echo '```'
            cat "$summary"
            echo '```'
        } >> "$GITHUB_STEP_SUMMARY"
    fi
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
    # Sanitize absolute host paths from retained logs.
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
    env)
        select_simulator
        write_environment_summary
        ;;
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
        echo "usage: Scripts/ci.sh {env|build|release|unit|ui-smoke|ui-full|all}" >&2
        exit 2
        ;;
esac

log "Completed: $MODE"
