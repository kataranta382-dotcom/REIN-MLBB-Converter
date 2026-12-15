#!/usr/bin/env bash
# Sign a built REIN .app with an Apple identity + direct-install provisioning profile.
# Required environment:
#   IOS_SIGNING_CERTIFICATE_P12_BASE64
#   IOS_SIGNING_CERTIFICATE_PASSWORD
#   IOS_SIGNING_PROVISIONING_PROFILE_BASE64
# Optional:
#   IOS_TARGET_DEVICE_UDID (required for development/ad-hoc profiles to guarantee
#   that the selected device is included; enterprise profiles do not need it).
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <unsigned-app-bundle> <output-ipa>" >&2
  exit 2
fi

APP_SOURCE="$1"
OUTPUT_IPA="$2"
: "${IOS_SIGNING_CERTIFICATE_P12_BASE64:?Missing IOS_SIGNING_CERTIFICATE_P12_BASE64}"
: "${IOS_SIGNING_CERTIFICATE_PASSWORD:?Missing IOS_SIGNING_CERTIFICATE_PASSWORD}"
: "${IOS_SIGNING_PROVISIONING_PROFILE_BASE64:?Missing IOS_SIGNING_PROVISIONING_PROFILE_BASE64}"

EXPECTED_BUNDLE_ID="com.rein.mlbbconverter"
[[ -d "$APP_SOURCE" && -s "$APP_SOURCE/Info.plist" ]] || {
  echo "ERROR: Source app bundle or Info.plist is missing." >&2
  exit 1
}

TMP_ROOT="$(mktemp -d "${RUNNER_TEMP:-/tmp}/rein-ios-sign-XXXXXX")"
KEYCHAIN="$TMP_ROOT/rein-signing.keychain-db"
KEYCHAIN_PASSWORD="$(openssl rand -base64 32)"
cleanup() {
  security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true
  rm -rf "$TMP_ROOT"
}
trap cleanup EXIT

CERT_P12="$TMP_ROOT/signing-cert.p12"
PROFILE="$TMP_ROOT/profile.mobileprovision"
PROFILE_PLIST="$TMP_ROOT/profile.plist"
CERT_PEM="$TMP_ROOT/signing-cert.pem"
CERT_DER="$TMP_ROOT/signing-cert.der"
ENTITLEMENTS="$TMP_ROOT/app-entitlements.plist"
APP="$TMP_ROOT/Payload/REINMLBBConverter.app"

printf '%s' "$IOS_SIGNING_CERTIFICATE_P12_BASE64" | /usr/bin/base64 -D > "$CERT_P12"
printf '%s' "$IOS_SIGNING_PROVISIONING_PROFILE_BASE64" | /usr/bin/base64 -D > "$PROFILE"
test -s "$CERT_P12"
test -s "$PROFILE"

security cms -D -i "$PROFILE" > "$PROFILE_PLIST"

# Validate profile identity, expiration, direct-install capability, target UDID,
# and that the p12 leaf certificate is one of the certificates embedded in it.
if ! openssl pkcs12 -in "$CERT_P12" -clcerts -nokeys \
    -passin env:IOS_SIGNING_CERTIFICATE_PASSWORD -out "$CERT_PEM" 2>/dev/null; then
  openssl pkcs12 -legacy -in "$CERT_P12" -clcerts -nokeys \
    -passin env:IOS_SIGNING_CERTIFICATE_PASSWORD -out "$CERT_PEM"
fi
openssl x509 -in "$CERT_PEM" -outform DER -out "$CERT_DER"

python3 - "$PROFILE_PLIST" "$CERT_DER" "$EXPECTED_BUNDLE_ID" "${IOS_TARGET_DEVICE_UDID:-}" "$ENTITLEMENTS" <<'PYTHON'
import datetime
import hashlib
import plistlib
import sys
from pathlib import Path

profile_path, cert_path, bundle_id, target_udid, entitlements_path = sys.argv[1:]
profile = plistlib.loads(Path(profile_path).read_bytes())
cert_sha1 = hashlib.sha1(Path(cert_path).read_bytes()).digest()

team_ids = profile.get("TeamIdentifier") or []
prefixes = profile.get("ApplicationIdentifierPrefix") or team_ids
if not team_ids or not prefixes:
    raise SystemExit("ERROR: Provisioning profile has no TeamIdentifier/ApplicationIdentifierPrefix.")

entitlements = profile.get("Entitlements") or {}
application_identifier = entitlements.get("application-identifier")
if not isinstance(application_identifier, str):
    raise SystemExit("ERROR: Provisioning profile has no application-identifier entitlement.")

prefix = prefixes[0]
profile_app_id = application_identifier
prefix_dot = prefix + "."
if not profile_app_id.startswith(prefix_dot):
    raise SystemExit("ERROR: Profile application-identifier prefix does not match its AppIdentifierPrefix.")
pattern = profile_app_id[len(prefix_dot):]
if pattern != bundle_id and not (pattern.endswith(".*") and bundle_id.startswith(pattern[:-1])):
    raise SystemExit(
        f"ERROR: Provisioning profile does not cover {bundle_id!r} (profile={profile_app_id!r})."
    )

expiration = profile.get("ExpirationDate")
if not isinstance(expiration, datetime.datetime):
    raise SystemExit("ERROR: Provisioning profile has no valid ExpirationDate.")
if expiration.tzinfo is None:
    expiration = expiration.replace(tzinfo=datetime.timezone.utc)
if expiration <= datetime.datetime.now(datetime.timezone.utc):
    raise SystemExit(f"ERROR: Provisioning profile expired at {expiration.isoformat()}.")

all_devices = bool(profile.get("ProvisionsAllDevices"))
devices = profile.get("ProvisionedDevices") or []
if not all_devices and not devices:
    raise SystemExit("ERROR: This is not a direct-install profile (no ProvisionedDevices or ProvisionsAllDevices).")
if not all_devices:
    if not target_udid:
        raise SystemExit(
            "ERROR: Set the IOS_TARGET_DEVICE_UDID repository variable for a development/ad-hoc profile."
        )
    normalized = target_udid.replace("-", "").lower()
    allowed = {str(value).replace("-", "").lower() for value in devices}
    if normalized not in allowed:
        raise SystemExit("ERROR: Target iPhone UDID is not included in this provisioning profile.")

developer_certificates = profile.get("DeveloperCertificates") or []
if not any(hashlib.sha1(value).digest() == cert_sha1 for value in developer_certificates):
    raise SystemExit("ERROR: The .p12 certificate is not trusted by this provisioning profile.")

# Expand wildcard app identifiers/keychain groups to the exact app bundle ID.
resolved = dict(entitlements)
if resolved.get("application-identifier") == prefix + ".*":
    resolved["application-identifier"] = prefix + "." + bundle_id
groups = resolved.get("keychain-access-groups")
if isinstance(groups, list):
    resolved["keychain-access-groups"] = [
        prefix + "." + bundle_id if value == prefix + ".*" else value
        for value in groups
    ]
Path(entitlements_path).write_bytes(plistlib.dumps(resolved, fmt=plistlib.FMT_XML, sort_keys=True))

print("PROVISIONING_PROFILE_VALID=YES")
print(f"PROFILE_EXPIRATION={expiration.isoformat()}")
print(f"PROFILE_TEAM={team_ids[0]}")
print(f"PROFILE_TYPE={'enterprise' if all_devices else 'device-scoped'}")
print(f"PROFILE_DEVICE_COUNT={len(devices)}")
print(f"PROFILE_BUNDLE_PATTERN={profile_app_id}")
PYTHON

security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security import "$CERT_P12" -k "$KEYCHAIN" -P "$IOS_SIGNING_CERTIFICATE_PASSWORD" \
  -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security list-keychains -d user -s "$KEYCHAIN" login.keychain-db

IDENTITY_HASH="$(security find-identity -v -p codesigning "$KEYCHAIN" | python3 -c '
import re, sys
rows = re.findall(r"^\\s*\\d+\\) ([0-9A-Fa-f]{40}) ", sys.stdin.read(), re.M)
if len(rows) != 1:
    raise SystemExit(f"Expected exactly one valid signing identity; found {len(rows)}.")
print(rows[0])
')"
P12_CERT_SHA1="$(openssl x509 -in "$CERT_PEM" -noout -fingerprint -sha1 | sed 's/.*=//; s/://g' | tr '[:lower:]' '[:upper:]')"
if [[ "$IDENTITY_HASH" != "$P12_CERT_SHA1" ]]; then
  echo "ERROR: Imported signing identity does not match the provisioning profile certificate." >&2
  exit 1
fi

mkdir -p "$(dirname "$APP")"
ditto "$APP_SOURCE" "$APP"
cp "$PROFILE" "$APP/embedded.mobileprovision"

# Re-sign nested executable code from the inside out. This includes the 82
# preserved runtime frameworks plus the audited texture codec frameworks.
while IFS= read -r -d '' CODE_FILE; do
  codesign --force --sign "$IDENTITY_HASH" --timestamp=none "$CODE_FILE"
done < <(find "$APP" -type f \( -name '*.dylib' -o -name '*.so' \) -print0)

while IFS= read -r -d '' CODE_BUNDLE; do
  codesign --force --sign "$IDENTITY_HASH" --timestamp=none "$CODE_BUNDLE"
done < <(find "$APP" -depth -type d \( -name '*.framework' -o -name '*.appex' -o -name '*.app' \) -print0)

codesign --force --sign "$IDENTITY_HASH" --entitlements "$ENTITLEMENTS" \
  --generate-entitlement-der --timestamp=none "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

SIGNED_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")"
[[ "$SIGNED_BUNDLE_ID" == "$EXPECTED_BUNDLE_ID" ]] || {
  echo "ERROR: Signed app bundle ID changed to $SIGNED_BUNDLE_ID." >&2
  exit 1
}
codesign -dv "$APP" 2>&1 | grep -F "Authority=" >/dev/null || {
  echo "ERROR: Main app does not contain a named Apple signing authority." >&2
  exit 1
}

mkdir -p "$TMP_ROOT/ipa/Payload"
ditto "$APP" "$TMP_ROOT/ipa/Payload/REINMLBBConverter.app"
mkdir -p "$(dirname "$OUTPUT_IPA")"
(cd "$TMP_ROOT/ipa" && /usr/bin/zip -qry "$OUTPUT_IPA" Payload)
unzip -tq "$OUTPUT_IPA" >/dev/null
test -s "$OUTPUT_IPA"

VERIFY_ROOT="$TMP_ROOT/verify"
mkdir -p "$VERIFY_ROOT"
ditto -x -k "$OUTPUT_IPA" "$VERIFY_ROOT"
codesign --verify --deep --strict --verbose=2 "$VERIFY_ROOT/Payload/REINMLBBConverter.app"
test -s "$VERIFY_ROOT/Payload/REINMLBBConverter.app/embedded.mobileprovision"
echo "SIGNED_IPA_VALIDATED=$OUTPUT_IPA"
echo "SIGNED_APP_BUNDLE_ID=$SIGNED_BUNDLE_ID"
