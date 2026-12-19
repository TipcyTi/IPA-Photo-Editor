#!/usr/bin/env bash
# Static guardrails for the runtime-offline requirement.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if grep -RInE 'URLSession|NWConnection|import[[:space:]]+Network|WKWebView|SFSafariViewController|CFNetwork|NSURLConnection|https?://' Mend/Sources; then
  echo "Found networking code in production app sources" >&2
  exit 1
fi
if grep -RInE 'ENABLE_BITCODE|com\.apple\.developer\.associated-domains|aps-environment|com\.apple\.developer\.icloud' Mend project.yml; then
  echo "Unexpected service entitlement or network capability" >&2
  exit 1
fi
if [[ ! -s Mend/Resources/PrivacyInfo.xcprivacy ]]; then
  echo "Privacy manifest missing" >&2
  exit 1
fi
echo "Offline audit passed: no network client, remote URL, or network capability in production sources/resources."

