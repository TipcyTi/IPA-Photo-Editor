#!/usr/bin/env bash
# Run the deterministic editor tests plus real Core ML inference on an iOS Simulator.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

UDID="$(xcrun simctl list devices available | awk -F '[()]' '/iPhone/ && !/unavailable/ {print $2; exit}')"
if [[ -z "${UDID:-}" ]]; then
  echo "No available iPhone Simulator device" >&2
  xcrun simctl list devices available >&2
  exit 1
fi
echo "MEND_SIMULATOR_UDID=$UDID"
xcrun simctl list devices | grep "$UDID" || true

rm -rf build/TestResults.xcresult build/DerivedDataTests
xcodebuild \
  -project Mend.xcodeproj \
  -scheme Mend \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedDataTests \
  -resultBundlePath build/TestResults.xcresult \
  -parallel-testing-enabled NO \
  -only-testing:MendTests \
  test \
  CODE_SIGNING_ALLOWED=YES \
  2>&1 | tee build/xcodebuild-test.log

