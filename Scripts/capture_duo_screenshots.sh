#!/bin/zsh
set -euo pipefail
cd "/Volumes/T7 Shield APFS/Nic Mac Backup/Developer/Mobile/iOS/Trallet"

UDID="76EA14D3-F4B9-4266-9948-B92D648F1F5C"
RAW="build/duo-capture-raw"
RESULT="build/duo-capture.xcresult"
LOG="build/duo-capture.log"
mkdir -p "$RAW"
rm -f "$RAW"/*.png
rm -rf "$RESULT"
: > "$LOG"

TEST_RUNNER_DUO_CAPTURE=1 xcodebuild \
  -project Trallet.xcodeproj -scheme Trallet \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedData-duo CODE_SIGNING_ALLOWED=NO \
  -resultBundlePath "$RESULT" \
  -only-testing:TralletUITests/FoldableCompatibilityUITests/testCaptureCandidatesForT5_6e \
  test > "$LOG" 2>&1 &
XPID=$!

capture() {
  local key="$1"
  local display="$2"
  local deadline=$(( $(date +%s) + 120 ))
  while ! grep -q "DUO_CAPTURE_READY $key" "$LOG"; do
    if ! kill -0 "$XPID" 2>/dev/null; then
      echo "xcodebuild exited before $key"
      tail -40 "$LOG"
      exit 1
    fi
    if [ "$(date +%s)" -gt "$deadline" ]; then
      echo "Timed out waiting for $key"
      tail -40 "$LOG"
      kill "$XPID" 2>/dev/null || true
      exit 1
    fi
    sleep 1
  done
  sleep 2
  xcrun simctl io "$UDID" screenshot --display="$display" "$RAW/$key.png"
  sips -g pixelWidth -g pixelHeight -g hasAlpha "$RAW/$key.png"
}

capture outer_en LCD
capture outer_id LCD
capture inner_en LCD-1
capture inner_id LCD-1

wait "$XPID" || { tail -50 "$LOG"; exit 1; }
grep -E "Test Case|TEST SUCCEEDED|TEST FAILED" "$LOG" | tail -10
