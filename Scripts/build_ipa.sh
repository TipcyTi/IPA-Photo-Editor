#!/usr/bin/env bash
# Build an arm64 device app WITHOUT signing and package it as an unsigned IPA.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

xcodebuild \
  -project Mend.xcodeproj \
  -scheme Mend \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  -parallel-testing-enabled NO \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  DEVELOPMENT_TEAM="" \
  build \
  2>&1 | tee build/xcodebuild-build.log

APP="$ROOT/build/DerivedData/Build/Products/Release-iphoneos/Mend.app"
if [[ ! -d "$APP" ]]; then
  echo "Expected app was not produced at $APP" >&2
  exit 1
fi

STAGE="$ROOT/build/ipa"
rm -rf "$STAGE" "$ROOT/dist"
mkdir -p "$STAGE/Payload" "$ROOT/dist"
ditto "$APP" "$STAGE/Payload/Mend.app"

(
  cd "$STAGE"
  /usr/bin/zip -q -r -y -X "$ROOT/dist/Mend-unsigned.ipa" Payload
)
(cd "$ROOT/dist" && shasum -a 256 Mend-unsigned.ipa > SHA256SUMS)
bash Scripts/verify_ipa.sh "$STAGE/Payload/Mend.app"

# Final archive-level assertion: no signing metadata made it into the ZIP.
unzip -Z1 "$ROOT/dist/Mend-unsigned.ipa" > "$ROOT/build/ipa-entries.txt"
if grep -Eq '(^|/)(_CodeSignature|CodeResources|embedded\.mobileprovision|SC_Info)(/|$)' "$ROOT/build/ipa-entries.txt"; then
  echo "Unexpected signing metadata found in final IPA" >&2
  exit 1
fi
if ! grep -q '^Payload/Mend.app/LaMa.mlmodelc/' "$ROOT/build/ipa-entries.txt"; then
  echo "LaMa.mlmodelc was not packaged in the final IPA" >&2
  exit 1
fi
if ! grep -q '^Payload/Mend.app/PrivacyInfo.xcprivacy$' "$ROOT/build/ipa-entries.txt"; then
  echo "PrivacyInfo.xcprivacy was not packaged in the final IPA" >&2
  exit 1
fi

echo "IPA generated: $ROOT/dist/Mend-unsigned.ipa"
cat "$ROOT/dist/SHA256SUMS"
