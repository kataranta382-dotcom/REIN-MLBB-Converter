#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?Usage: sign_embedded_frameworks_adhoc.sh <app-path> [sign|verify-only]}"
MODE="${2:-sign}"
FRAMEWORK_DIR="$APP_PATH/Frameworks"

if [[ "$MODE" != "sign" && "$MODE" != "verify-only" ]]; then
  echo "ERROR: Mode must be 'sign' or 'verify-only'." >&2
  exit 2
fi
if [[ ! -d "$APP_PATH" || ! -f "$APP_PATH/Info.plist" ]]; then
  echo "ERROR: App bundle is missing or invalid: $APP_PATH" >&2
  exit 1
fi
if [[ ! -d "$FRAMEWORK_DIR" ]]; then
  echo "ERROR: Embedded Frameworks directory is missing: $FRAMEWORK_DIR" >&2
  exit 1
fi

shopt -s nullglob
FRAMEWORKS=("$FRAMEWORK_DIR"/*.framework)
if [[ ${#FRAMEWORKS[@]} -eq 0 ]]; then
  echo "ERROR: No embedded frameworks were found in $FRAMEWORK_DIR" >&2
  exit 1
fi

VERIFIED=0
for FRAMEWORK in "${FRAMEWORKS[@]}"; do
  INFO_PLIST="$FRAMEWORK/Info.plist"
  if [[ ! -s "$INFO_PLIST" ]]; then
    echo "ERROR: Framework Info.plist is missing: $FRAMEWORK" >&2
    exit 1
  fi

  EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$INFO_PLIST")"
  if [[ -z "$EXECUTABLE" || ! -s "$FRAMEWORK/$EXECUTABLE" ]]; then
    echo "ERROR: Framework executable is missing: $FRAMEWORK/$EXECUTABLE" >&2
    exit 1
  fi

  if [[ "$MODE" == "sign" ]]; then
    if /usr/bin/codesign --verify --strict --verbose=0 "$FRAMEWORK" >/dev/null 2>&1; then
      echo "PRESERVED_VALID_FRAMEWORK_SIGNATURE: $(basename "$FRAMEWORK")"
    else
      echo "APPLYING_ADHOC_FRAMEWORK_SIGNATURE: $(basename "$FRAMEWORK")"
      /usr/bin/codesign --force --sign - --timestamp=none "$FRAMEWORK"
    fi
  fi

  /usr/bin/codesign --verify --strict --verbose=2 "$FRAMEWORK"
  VERIFIED=$((VERIFIED + 1))
done

echo "EMBEDDED_FRAMEWORK_SIGNATURES_VERIFIED=$VERIFIED"
echo "MAIN_APP_SIGNATURE_LEFT_UNSIGNED_FOR_ESIGN_KSIGN=YES"
