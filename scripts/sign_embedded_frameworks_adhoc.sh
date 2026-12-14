#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?Usage: sign_embedded_frameworks_adhoc.sh <app-path> [strip-for-sideload|verify-stripped]}"
MODE="${2:-strip-for-sideload}"
FRAMEWORK_DIR="$APP_PATH/Frameworks"

if [[ "$MODE" != "strip-for-sideload" && "$MODE" != "verify-stripped" ]]; then
  echo "ERROR: Mode must be 'strip-for-sideload' or 'verify-stripped'." >&2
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

STRIPPED=0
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

  if [[ "$MODE" == "strip-for-sideload" ]]; then
    # The prior ESign-ready reference IPA shipped all 84 frameworks without
    # nested signatures. Let SideStore sign every nested bundle uniformly
    # with the device-specific certificate and provisioning profile.
    /usr/bin/codesign --remove-signature "$FRAMEWORK" >/dev/null 2>&1 || true
    find "$FRAMEWORK" -type d -name _CodeSignature -prune -exec rm -rf {} +
    STRIPPED=$((STRIPPED + 1))
  fi

  if /usr/bin/codesign --verify --strict --verbose=0 "$FRAMEWORK" >/dev/null 2>&1; then
    echo "ERROR: Framework still has a valid code signature: $(basename "$FRAMEWORK")" >&2
    exit 1
  fi
  if find "$FRAMEWORK" -type d -name _CodeSignature -print -quit | grep -q .; then
    echo "ERROR: Framework still contains _CodeSignature: $(basename "$FRAMEWORK")" >&2
    exit 1
  fi
done

echo "UNSIGNED_EMBEDDED_FRAMEWORKS_VERIFIED=${#FRAMEWORKS[@]}"
echo "FRAMEWORK_SIGNATURES_REMOVED=$STRIPPED"
echo "MAIN_APP_AND_FRAMEWORKS_LEFT_UNSIGNED_FOR_SIDESTORE=YES"
