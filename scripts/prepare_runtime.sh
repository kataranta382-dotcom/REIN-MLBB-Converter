#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 /path/to/ISHA_Converter_iOS.ipa" >&2
  exit 2
fi
IPA="$1"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if [[ ! -f "$IPA" ]]; then
  echo "IPA not found: $IPA" >&2
  exit 1
fi
unzip -q "$IPA" -d "$TMP"
APP="$TMP/Payload/IshaConverteriOS.app"
if [[ ! -d "$APP" ]]; then
  echo "Expected Payload/IshaConverteriOS.app inside the supplied IPA." >&2
  exit 1
fi

DEST="$ROOT/ios/Runtime"
rm -rf "$DEST"
mkdir -p "$DEST"
copy_tree() {
  local source="$1" destination="$2"
  if command -v ditto >/dev/null 2>&1; then
    ditto "$source" "$destination"
  else
    mkdir -p "$destination"
    cp -a "$source"/. "$destination"/
  fi
}

for ITEM in Frameworks python app app_packages; do
  if [[ ! -d "$APP/$ITEM" ]]; then
    echo "Missing required IPA folder: $ITEM" >&2
    exit 1
  fi
  copy_tree "$APP/$ITEM" "$DEST/$ITEM"
done

# Ensure no compiled Python bytecode is carried into the local runtime copy.
find "$DEST" -type d -name '__pycache__' -prune -exec rm -rf {} +
find "$DEST" -type f -name '*.pyc' -delete

echo "Local REIN runtime prepared at: $DEST"
echo "Do NOT commit ios/Runtime: it contains large binary runtimes and game-specific shader resources."
