#!/usr/bin/env bash
set -euo pipefail

APP_PATH="${1:?Usage: sign_embedded_frameworks_adhoc.sh <app-path> [preserve-reference-signatures|verify-reference-signatures]}"
MODE="${2:-preserve-reference-signatures}"
FRAMEWORK_DIR="$APP_PATH/Frameworks"

if [[ "$MODE" != "preserve-reference-signatures" && "$MODE" != "verify-reference-signatures" ]]; then
  echo "ERROR: Mode must be 'preserve-reference-signatures' or 'verify-reference-signatures'." >&2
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
if [[ ${#FRAMEWORKS[@]} -lt 80 ]]; then
  echo "ERROR: Expected the full embedded Python runtime; found only ${#FRAMEWORKS[@]} frameworks." >&2
  exit 1
fi

SIGNED=0
for FRAMEWORK in "${FRAMEWORKS[@]}"; do
  NAME="$(basename "$FRAMEWORK")"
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

  case "$NAME" in
    HighTextureDecoder.framework|AstcEncoder.framework)
      if [[ "$MODE" == "preserve-reference-signatures" ]]; then
        # These two frameworks did not exist in Build #1300. Give them the
        # same ad-hoc framework signature format as the preserved runtime.
        /usr/bin/codesign --force --sign - --timestamp=none "$FRAMEWORK"
      fi
      ;;
    *)
      # Do not strip or replace the signed framework payload inherited from
      # the known-working Build #1300 runtime archive.
      ;;
  esac

  if ! /usr/bin/codesign --verify --strict --verbose=0 "$FRAMEWORK" >/dev/null 2>&1; then
    echo "ERROR: Framework signature is missing or invalid: $NAME" >&2
    exit 1
  fi
  if [[ ! -s "$FRAMEWORK/_CodeSignature/CodeResources" ]]; then
    echo "ERROR: Framework CodeResources is missing: $NAME" >&2
    exit 1
  fi
  SIGNED=$((SIGNED + 1))
done

for REQUIRED in HighTextureDecoder.framework AstcEncoder.framework; do
  if [[ ! -d "$FRAMEWORK_DIR/$REQUIRED" ]]; then
    echo "ERROR: Required native codec framework is missing: $REQUIRED" >&2
    exit 1
  fi
done

echo "VALID_FRAMEWORK_SIGNATURES=$SIGNED"
echo "REFERENCE_RUNTIME_FRAMEWORK_SIGNATURES_PRESERVED=YES"
echo "NEW_NATIVE_CODEC_FRAMEWORKS_ADHOC_SIGNED=YES"
echo "MAIN_APP_LEFT_UNSIGNED_FOR_SIDELoading=YES"
