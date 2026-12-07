#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 /path/to/ISHA_Converter_iOS.ipa" >&2
  exit 2
fi

IPA="$1"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/ios/Runtime"
APP_NAME="IshaConverteriOS.app"

if [[ ! -f "$IPA" ]]; then
  echo "IPA not found: $IPA" >&2
  exit 1
fi

TMP="$(mktemp -d "$ROOT/.runtime-stage.XXXXXX")"
STAGE="$TMP/Runtime"
BACKUP_BASE="$ROOT/ios/Runtime.backup.$(date +%Y%m%d-%H%M%S)"
BACKUP="$BACKUP_BASE"
BACKUP_SUFFIX=1
while [[ -e "$BACKUP" ]]; do
  BACKUP="${BACKUP_BASE}.${BACKUP_SUFFIX}"
  BACKUP_SUFFIX=$((BACKUP_SUFFIX + 1))
done

cleanup() {
  rm -rf "$TMP"
}
trap cleanup EXIT

echo "Validating IPA..."
if ! unzip -tq "$IPA" >/dev/null; then
  echo "Invalid or damaged IPA archive." >&2
  exit 1
fi

unzip -q "$IPA" -d "$TMP/extracted"

APP="$TMP/extracted/Payload/$APP_NAME"

if [[ ! -d "$APP" ]]; then
  echo "Expected Payload/$APP_NAME inside IPA." >&2
  exit 1
fi

for ITEM in Frameworks python app app_packages; do
  if [[ ! -d "$APP/$ITEM" ]]; then
    echo "Missing required IPA folder: $ITEM" >&2
    exit 1
  fi
done

mkdir -p "$STAGE"

copy_tree() {
  local source="$1"
  local destination="$2"

  mkdir -p "$destination"

  if command -v ditto >/dev/null 2>&1; then
    ditto "$source" "$destination"
  else
    cp -a "$source"/. "$destination"/
  fi
}

echo "Staging runtime..."
for ITEM in Frameworks python app app_packages; do
  copy_tree "$APP/$ITEM" "$STAGE/$ITEM"
done

# Stage current source bridges and the conversion engine over older runtime copies.
cp "$ROOT/python/converter_bridge.py" "$STAGE/app/converter_bridge.py"
cp "$ROOT/python/mlbb_ios_converter.py" "$STAGE/app/mlbb_ios_converter.py"
grep -q '^class Converter:' "$STAGE/app/mlbb_ios_converter.py"
cp "$ROOT/python/skin_replacement_bridge.py" "$STAGE/app/skin_replacement_bridge.py"
cp "$ROOT/python/3105_batch_bridge.py" "$STAGE/app/3105_batch_bridge.py"

echo "Validating staged runtime..."
for ITEM in Frameworks python app app_packages; do
  if [[ ! -d "$STAGE/$ITEM" ]]; then
    echo "Staging validation failed: $ITEM" >&2
    exit 1
  fi
done

if [[ ! -f "$STAGE/Frameworks/Python.framework/Python" ]]; then
  echo "Missing Python.framework/Python." >&2
  exit 1
fi

if [[ ! -d "$STAGE/python/lib/python3.14" ]]; then
  echo "Missing Python 3.14 standard library." >&2
  exit 1
fi

if [[ ! -f "$STAGE/app/converter_bridge.py" ]]; then
  echo "Missing converter_bridge.py." >&2
  exit 1
fi

if ! grep -q '^class Converter:' "$STAGE/app/mlbb_ios_converter.py"; then
  echo "Missing restored Converter class in mlbb_ios_converter.py" >&2
  exit 1
fi

if [[ ! -f "$STAGE/app/3105_batch_bridge.py" ]]; then
    echo "Missing 3105_batch_bridge.py." >&2
    exit 1
fi

if [[ ! -d "$STAGE/app_packages/UnityPy" ]]; then
  echo "Missing UnityPy package." >&2
  exit 1
fi

find "$STAGE" -type d -name '__pycache__' -prune -exec rm -rf {} +
find "$STAGE" -type f -name '*.pyc' -delete

echo "Staged runtime size:"
du -sh "$STAGE"

if [[ -e "$DEST" ]]; then
  echo "Preserving current runtime at:"
  echo "$BACKUP"
  mv "$DEST" "$BACKUP"
fi

if ! mv "$STAGE" "$DEST"; then
  echo "Runtime installation failed." >&2

  if [[ -e "$BACKUP" && ! -e "$DEST" ]]; then
    mv "$BACKUP" "$DEST"
    echo "Previous runtime restored."
  fi

  exit 1
fi

echo "Runtime successfully prepared at: $DEST"
if [[ -e "$BACKUP" ]]; then
  echo "Previous runtime backup retained at: $BACKUP"
fi
echo "Do NOT commit ios/Runtime or its backup."
