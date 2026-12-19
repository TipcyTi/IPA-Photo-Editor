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

rm -rf build/UIResults.xcresult build/DerivedDataUI build/ui-attachments
xcodebuild \
  -project Mend.xcodeproj \
  -scheme Mend \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedDataUI \
  -resultBundlePath build/UIResults.xcresult \
  -parallel-testing-enabled NO \
  -only-testing:MendUITests \
  test \
  CODE_SIGNING_ALLOWED=YES \
  2>&1 | tee build/xcodebuild-ui.log

mkdir -p build/ui-attachments
xcrun xcresulttool export attachments \
  --path build/UIResults.xcresult \
  --output-path build/ui-attachments
find build/ui-attachments -maxdepth 2 -type f -print

