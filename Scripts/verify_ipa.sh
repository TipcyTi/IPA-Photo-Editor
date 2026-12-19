#!/usr/bin/env bash
# Inspect the built app and emit reproducible architecture/package evidence.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${1:-$ROOT/build/ipa/Payload/Mend.app}"
REPORT="$ROOT/build/verification/ipa-report.txt"
mkdir -p "$(dirname "$REPORT")" "$ROOT/dist"

plist_value() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$APP/Info.plist"
}

BUNDLE_ID="$(plist_value CFBundleIdentifier)"
VERSION="$(plist_value CFBundleShortVersionString)"
BUILD_NUMBER="$(plist_value CFBundleVersion)"
MINIMUM_OS="$(plist_value MinimumOSVersion)"
ARCHS="$(lipo -archs "$APP/Mend")"

[[ "$BUNDLE_ID" == "com.tipcyti.mend" ]]
[[ "$MINIMUM_OS" == "17.0" ]]
[[ "$ARCHS" == *arm64* ]]
[[ -d "$APP/LaMa.mlmodelc" ]]
[[ -f "$APP/PrivacyInfo.xcprivacy" ]]
[[ -f "$APP/LaMa-Apache-2.0.txt" ]]
[[ -f "$APP/LaMa-Model-Card.md" ]]
[[ -f "$APP/LaMa-SHA256SUMS.txt" ]]
[[ -x "$APP/Mend" ]]

if [[ -e "$APP/_CodeSignature" || -e "$APP/embedded.mobileprovision" || -e "$APP/CodeResources" || -e "$APP/SC_Info" ]]; then
  echo "Signing metadata unexpectedly exists in $APP" >&2
  exit 1
fi

set +e
codesign -dv --verbose=2 "$APP" > "$ROOT/build/codesign-check.log" 2>&1
CODESIGN_STATUS=$?
set -e
if [[ "$CODESIGN_STATUS" -eq 0 ]]; then
  echo "codesign unexpectedly recognized the app as signed" >&2
  cat "$ROOT/build/codesign-check.log" >&2
  exit 1
fi

MODEL_FILES="$(find "$APP/LaMa.mlmodelc" -type f | wc -l | tr -d ' ')"
APP_KIB="$(du -sk "$APP" | awk '{print $1}')"
MODEL_KIB="$(du -sk "$APP/LaMa.mlmodelc" | awk '{print $1}')"
APP_EXECUTABLE_BYTES="$(stat -f %z "$APP/Mend")"
CERT_LINES="$(grep -Ec '^Developer ID|^Authority:|Signature=adhoc|TeamIdentifier=[A-Z0-9]' "$ROOT/build/codesign-check.log" || true)"
[[ "$CERT_LINES" == "0" ]]

cat > "$REPORT" <<EOF
artifact: Mend-unsigned.ipa
bundle_id: $BUNDLE_ID
version: $VERSION
build: $BUILD_NUMBER
minimum_ios: $MINIMUM_OS
architectures: $ARCHS
executable_bytes: $APP_EXECUTABLE_BYTES
app_size_kib: $APP_KIB
bundled_model: LaMa.mlmodelc
bundled_model_files: $MODEL_FILES
bundled_model_size_kib: $MODEL_KIB
bundled_model_license: Apache-2.0
code_signature: none
provisioning_profile: none
privacy_manifest: bundled
certificates: none
EOF

if [[ -f "$ROOT/dist/SHA256SUMS" ]]; then
  IPA_SHA="$(awk '{print $1}' "$ROOT/dist/SHA256SUMS")"
  IPA_BYTES="$(stat -f %z "$ROOT/dist/Mend-unsigned.ipa")"
else
  IPA_SHA="pending archive"
  IPA_BYTES="pending archive"
fi
{
  echo "ipa_sha256: $IPA_SHA"
  echo "ipa_bytes: $IPA_BYTES"
} >> "$REPORT"

{
  echo "artifact=Mend-unsigned.ipa"
  echo "sha256=$IPA_SHA"
  echo "bytes=$IPA_BYTES"
  echo "bundle_id=$BUNDLE_ID"
  echo "version=$VERSION ($BUILD_NUMBER)"
  echo "minimum_ios=$MINIMUM_OS"
  echo "architectures=$ARCHS"
  echo "signed=false"
  echo "provisioning_profile=none"
  echo "bundled_model=LaMa.mlmodelc"
  echo "model_license=Apache-2.0"
  echo "compute_units=all"
} > "$ROOT/dist/BUILD_INFO.txt"

cat "$REPORT"
