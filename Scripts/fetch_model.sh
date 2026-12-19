#!/usr/bin/env bash
# Fetch the unmodified LaMa Core ML model from its pinned GitHub Release backup.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODEL="$ROOT/Mend/Resources/LaMa.mlpackage"
WORK="$ROOT/build/model-download"
ARCHIVE="$WORK/LaMa.mlpackage.zip"
URL="$(python3 Scripts/model_lock.py github-url)"

mkdir -p "$WORK"
if [[ ! -d "$MODEL" ]]; then
  echo "Downloading $URL"
  rm -f "$ARCHIVE"
  curl --fail --location --silent --show-error \
    --retry 8 --retry-all-errors --retry-delay 4 \
    --connect-timeout 30 --max-time 900 \
    --output "$ARCHIVE" "$URL"
  python3 Scripts/model_lock.py archive "$ARCHIVE"

  echo "Extracting model package"
  EXTRACT="$WORK/extracted"
  rm -rf "$EXTRACT"
  mkdir -p "$EXTRACT"
  unzip -q "$ARCHIVE" -d "$EXTRACT"
  PACKAGE="$(find "$EXTRACT" -type d -name LaMa.mlpackage -not -path '*/__MACOSX/*' -print -quit)"
  if [[ -z "$PACKAGE" ]]; then
    echo "LaMa.mlpackage was not found in the downloaded archive" >&2
    exit 1
  fi
  mkdir -p "$ROOT/Mend/Resources"
  rm -rf "$MODEL"
  mv "$PACKAGE" "$MODEL"
fi

python3 Scripts/model_lock.py directory "$ROOT/Mend/Resources"
