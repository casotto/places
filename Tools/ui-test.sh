#!/bin/bash
# Runs the UI tests on the test simulator (default: places-test).
#   Tools/ui-test.sh            flows on the built-in list, no network needed
#   Tools/ui-test.sh live       pull from the real tower (Mac on the home network)
set -euo pipefail
cd "$(dirname "$0")/.."
NAME="${DEVICE:-places-test}"
UDID=$(xcrun simctl list devices available | grep -F "    $NAME (" | head -1 | grep -oE '[0-9A-F-]{36}')
[ -n "$UDID" ] || { echo "No simulator named $NAME" >&2; exit 1; }
CLASS=PlacesFlowTests
[ "${1:-}" = "live" ] && CLASS=PlacesLiveTowerTests
xcodegen generate --use-cache --quiet
mkdir -p build
xcodebuild test -project Places.xcodeproj -scheme PlacesUI -destination "id=$UDID" \
  -derivedDataPath build/dd-test -only-testing:"PlacesUITests/$CLASS" > build/ui-test.log 2>&1 || true
grep -E "Test Case .* (passed|failed)|error:|Executed .* tests" build/ui-test.log | sed "s|$PWD/||"
grep -q "TEST SUCCEEDED" build/ui-test.log
