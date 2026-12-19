#!/usr/bin/env bash
# Exercise the real app on an iOS Simulator and export its screenshots.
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

# Reuse the unit-test DerivedData from this job: app sources are identical
# and the UI bundle gets built incrementally.
rm -rf build/UIResults.xcresult build/UIResults-light.xcresult build/UIResults-dark.xcresult build/ui-attachments
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
trap 'xcrun simctl ui "$UDID" appearance light >/dev/null 2>&1 || true' EXIT

# XCUIDevice.appearance is ignored by xcodebuild on recent simulators.
# Switching the Simulator's real system appearance exercises the app's
# adaptive colors exactly as a device setting change would.
xcrun simctl ui "$UDID" appearance light
sleep 1
mkdir -p build/ui-attachments/light
xcodebuild \
  -project Mend.xcodeproj \
  -scheme Mend \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedDataTests \
  -resultBundlePath build/UIResults-light.xcresult \
  -parallel-testing-enabled NO \
  -only-testing:MendUITests/MendUITests/testLightFlowAndSave \
  test \
  CODE_SIGNING_ALLOWED=YES \
  2>&1 | tee build/xcodebuild-ui-light.log

xcrun xcresulttool export attachments \
  --path build/UIResults-light.xcresult \
  --output-path build/ui-attachments/light

xcrun simctl ui "$UDID" appearance dark
sleep 1
mkdir -p build/ui-attachments/dark
xcodebuild \
  -project Mend.xcodeproj \
  -scheme Mend \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedDataTests \
  -resultBundlePath build/UIResults-dark.xcresult \
  -parallel-testing-enabled NO \
  -only-testing:MendUITests/MendUITests/testDarkAppearanceAndLocalRepair \
  test \
  CODE_SIGNING_ALLOWED=YES \
  2>&1 | tee build/xcodebuild-ui-dark.log

xcrun xcresulttool export attachments \
  --path build/UIResults-dark.xcresult \
  --output-path build/ui-attachments/dark

xcrun simctl ui "$UDID" appearance light
find build/ui-attachments -maxdepth 2 -type f -print
