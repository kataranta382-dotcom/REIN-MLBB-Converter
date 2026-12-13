#!/usr/bin/env bash
set -euo pipefail
umask 077
ARCHIVE_PATH="${1:?Usage: sign_ios_archive.sh <archive-path> <output-directory>}"
OUTPUT_DIR="${2:?Usage: sign_ios_archive.sh <archive-path> <output-directory>}"
SIGNED_IPA="$OUTPUT_DIR/REIN-MLBB-Converter-Signed.ipa"
P12_B64="${IOS_CERTIFICATE_P12_BASE64:-}"
P12_PASSWORD="${IOS_CERTIFICATE_PASSWORD:-}"
PROFILE_B64="${IOS_PROVISIONING_PROFILE_BASE64:-}"

if [[ -z "$P12_B64" && -z "$P12_PASSWORD" && -z "$PROFILE_B64" ]]; then
  echo "IOS_SIGNING_SKIPPED: signing secrets are not configured; retaining the unsigned IPA."
  exit 0
fi
if [[ -z "$P12_B64" || -z "$P12_PASSWORD" || -z "$PROFILE_B64" ]]; then
  echo "ERROR: Configure all three GitHub Actions secrets: IOS_CERTIFICATE_P12_BASE64, IOS_CERTIFICATE_PASSWORD, IOS_PROVISIONING_PROFILE_BASE64."
  exit 1
fi
if [[ ! -d "$ARCHIVE_PATH" || ! -f "$ARCHIVE_PATH/Info.plist" ]]; then
  echo "ERROR: Xcode archive is missing or invalid: $ARCHIVE_PATH"
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/rein-ios-signing.XXXXXX")"
KEYCHAIN="$WORK_DIR/rein-signing.keychain-db"
KEYCHAIN_PASSWORD="$(python3 -c 'import secrets; print(secrets.token_urlsafe(32))')"
PROFILE_SOURCE="$WORK_DIR/profile.mobileprovision"
PROFILE_PLIST="$WORK_DIR/profile.plist"
EXPORT_OPTIONS="$WORK_DIR/ExportOptions.plist"
EXPORT_DIR="$WORK_DIR/export"
VERIFY_DIR="$WORK_DIR/verify"
CERTIFICATE="$WORK_DIR/signing.p12"
cleanup() {
  if [[ -f "$KEYCHAIN" ]]; then security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true; fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

python3 - "$CERTIFICATE" "$PROFILE_SOURCE" <<'PYTHON'
import base64, os, pathlib, sys
for env_name, destination in (
    ("IOS_CERTIFICATE_P12_BASE64", pathlib.Path(sys.argv[1])),
    ("IOS_PROVISIONING_PROFILE_BASE64", pathlib.Path(sys.argv[2])),
):
    encoded = "".join(os.environ[env_name].split())
    try: payload = base64.b64decode(encoded, validate=True)
    except Exception as exc: raise SystemExit(f"ERROR: {env_name} is not valid base64: {exc}")
    if not payload: raise SystemExit(f"ERROR: {env_name} decoded to an empty file.")
    destination.write_bytes(payload)
PYTHON
security cms -D -i "$PROFILE_SOURCE" -o "$PROFILE_PLIST"

APP_PATH="$ARCHIVE_PATH/Products/Applications/REINMLBBConverter.app"
if [[ ! -d "$APP_PATH" || ! -f "$APP_PATH/Info.plist" ]]; then
  echo "ERROR: REINMLBBConverter.app is missing from the archive."
  exit 1
fi

python3 - "$APP_PATH/Info.plist" "$PROFILE_PLIST" "$EXPORT_OPTIONS" <<'PYTHON'
from __future__ import annotations
import datetime as dt, plistlib, sys
from pathlib import Path
app = plistlib.loads(Path(sys.argv[1]).read_bytes())
profile = plistlib.loads(Path(sys.argv[2]).read_bytes())
bundle_id = app.get("CFBundleIdentifier")
if not isinstance(bundle_id, str) or not bundle_id or "$(" in bundle_id:
    raise SystemExit(f"ERROR: Invalid archived app bundle identifier: {bundle_id!r}")
name, uuid = profile.get("Name"), profile.get("UUID")
teams = profile.get("TeamIdentifier") or []
prefixes = profile.get("ApplicationIdentifierPrefix") or []
entitlements = profile.get("Entitlements") or {}
app_identifier = entitlements.get("application-identifier")
team_entitlement = entitlements.get("com.apple.developer.team-identifier")
expiration = profile.get("ExpirationDate")
if not name or not uuid or not teams or not prefixes:
    raise SystemExit("ERROR: Provisioning profile is missing Name, UUID, TeamIdentifier, or ApplicationIdentifierPrefix.")
if not isinstance(expiration, dt.datetime):
    raise SystemExit("ERROR: Provisioning profile has no valid expiration date.")
if expiration.replace(tzinfo=dt.timezone.utc) <= dt.datetime.now(dt.timezone.utc):
    raise SystemExit(f"ERROR: Provisioning profile expired on {expiration.isoformat()}.")
team_id = str(teams[0])
if team_entitlement and team_entitlement != team_id:
    raise SystemExit("ERROR: Provisioning profile TeamIdentifier and team entitlement do not match.")
if not isinstance(app_identifier, str):
    raise SystemExit("ERROR: Provisioning profile has no application-identifier entitlement.")
bundle_matches = False
for prefix in prefixes:
    marker = str(prefix) + "."
    if app_identifier.startswith(marker):
        allowed = app_identifier[len(marker):]
        if allowed == bundle_id or (allowed.endswith(".*") and bundle_id.startswith(allowed[:-1])):
            bundle_matches = True
            break
if not bundle_matches:
    raise SystemExit(f"ERROR: Provisioning profile App ID mismatch. App={bundle_id}; profile={app_identifier}")
devices = profile.get("ProvisionedDevices") or []
if profile.get("ProvisionsAllDevices"):
    method = "enterprise"
elif devices and entitlements.get("get-task-allow") is True:
    method = "development"
elif devices:
    method = "ad-hoc"
else:
    raise SystemExit("ERROR: App Store-only profiles cannot be used for direct device installation.")
options = {
    "method": method,
    "signingStyle": "manual",
    "teamID": team_id,
    "provisioningProfiles": {bundle_id: name},
    "stripSwiftSymbols": True,
    "manageAppVersionAndBuildNumber": False,
}
Path(sys.argv[3]).write_bytes(plistlib.dumps(options, fmt=plistlib.FMT_XML, sort_keys=True))
print(f"Provisioning profile validated: {name}")
print(f"Bundle ID: {bundle_id}")
print(f"Team ID: {team_id}")
print(f"Profile type: {method}")
if devices: print(f"Registered devices in profile: {len(devices)}")
PYTHON

PROFILE_UUID="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$PROFILE_PLIST")"
mkdir -p "$HOME/Library/MobileDevice/Provisioning Profiles"
cp "$PROFILE_SOURCE" "$HOME/Library/MobileDevice/Provisioning Profiles/$PROFILE_UUID.mobileprovision"
security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security set-keychain-settings -lut 21600 "$KEYCHAIN"
security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
security list-keychains -d user -s "$KEYCHAIN"
security import "$CERTIFICATE" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
IDENTITY_REPORT="$WORK_DIR/identities.txt"
security find-identity -v -p codesigning "$KEYCHAIN" | tee "$IDENTITY_REPORT"
if ! grep -Eq '[1-9][0-9]* valid identities found' "$IDENTITY_REPORT"; then
  echo "ERROR: The P12 did not provide a valid Apple code-signing identity and private key."
  exit 1
fi

# Only use an identity explicitly embedded in this provisioning profile.
# This prevents Xcode from selecting another certificate from the imported P12.
SIGNING_CERT_HASH="$(python3 - "$PROFILE_PLIST" "$IDENTITY_REPORT" "$EXPORT_OPTIONS" <<'PYTHON'
import hashlib, pathlib, plistlib, re, sys
profile_path, identity_path, options_path = map(pathlib.Path, sys.argv[1:])
profile = plistlib.loads(profile_path.read_bytes())
identity_text = identity_path.read_text(encoding="utf-8", errors="replace")
identities = re.findall(r'\\b([0-9A-Fa-f]{40})\\b(?=\\s+")', identity_text)
if not identities:
    raise SystemExit("ERROR: security found no readable code-signing identity fingerprints.")
profile_certs = profile.get("DeveloperCertificates") or []
if not profile_certs:
    raise SystemExit("ERROR: Provisioning profile contains no DeveloperCertificates.")
profile_hashes = {hashlib.sha1(cert).hexdigest().upper() for cert in profile_certs}
matches = [identity.upper() for identity in identities if identity.upper() in profile_hashes]
if not matches:
    raise SystemExit(
        "ERROR: The P12 signing certificate is not listed in this provisioning profile. "
        "Use the matching P12/profile pair from the same certificate issuance."
    )
selected = matches[0]
options = plistlib.loads(options_path.read_bytes())
options["signingCertificate"] = selected
options_path.write_bytes(plistlib.dumps(options, fmt=plistlib.FMT_XML, sort_keys=True))
print(selected)
PYTHON
)"
echo "Matched signing certificate fingerprint: $SIGNING_CERT_HASH"
echo "Provisioning profile and P12 certificate match."

mkdir -p "$EXPORT_DIR"
xcodebuild -exportArchive -archivePath "$ARCHIVE_PATH" -exportPath "$EXPORT_DIR" -exportOptionsPlist "$EXPORT_OPTIONS"
EXPORT_IPA="$(find "$EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print -quit)"
if [[ -z "$EXPORT_IPA" || ! -s "$EXPORT_IPA" ]]; then
  echo "ERROR: Xcode export completed without producing an IPA."
  exit 1
fi
cp "$EXPORT_IPA" "$SIGNED_IPA"
mkdir -p "$VERIFY_DIR"
ditto -x -k "$SIGNED_IPA" "$VERIFY_DIR"
APP_COUNT="$(find "$VERIFY_DIR/Payload" -maxdepth 1 -type d -name '*.app' | wc -l | tr -d ' ')"
if [[ "$APP_COUNT" != "1" ]]; then
  echo "ERROR: Signed IPA must contain exactly one app in Payload; found $APP_COUNT."
  exit 1
fi
SIGNED_APP="$(find "$VERIFY_DIR/Payload" -maxdepth 1 -type d -name '*.app' -print -quit)"
if [[ ! -s "$SIGNED_APP/embedded.mobileprovision" ]]; then
  echo "ERROR: Signed IPA does not contain embedded.mobileprovision. The profile may have been excluded."
  exit 1
fi
security cms -D -i "$SIGNED_APP/embedded.mobileprovision" -o "$WORK_DIR/exported-profile.plist"
python3 - "$APP_PATH/Info.plist" "$SIGNED_APP/Info.plist" "$PROFILE_PLIST" "$WORK_DIR/exported-profile.plist" <<'PYTHON'
import plistlib, sys
from pathlib import Path
archive_app, signed_app, source_profile, embedded_profile = [
    plistlib.loads(Path(p).read_bytes()) for p in sys.argv[1:]
]
if archive_app.get("CFBundleIdentifier") != signed_app.get("CFBundleIdentifier"):
    raise SystemExit("ERROR: Bundle ID changed during IPA export.")
if source_profile.get("UUID") != embedded_profile.get("UUID"):
    raise SystemExit("ERROR: Exported IPA contains a different provisioning profile.")
if embedded_profile.get("TeamIdentifier") != source_profile.get("TeamIdentifier"):
    raise SystemExit("ERROR: Embedded provisioning profile Team ID mismatch.")
print("IPA bundle ID and embedded provisioning profile verified.")
PYTHON
# Confirm that the exported app was signed by the same certificate that
# was validated against DeveloperCertificates in the provisioning profile.
(
  cd "$WORK_DIR"
  codesign -d --extract-certificates "$SIGNED_APP" >/dev/null 2>&1
)
python3 - "$WORK_DIR/codesign0" "$SIGNING_CERT_HASH" <<'PYTHON'
import hashlib, pathlib, sys
certificate = pathlib.Path(sys.argv[1])
if not certificate.is_file():
    raise SystemExit("ERROR: Could not extract the app's signing leaf certificate.")
actual = hashlib.sha1(certificate.read_bytes()).hexdigest().upper()
expected = sys.argv[2].upper()
if actual != expected:
    raise SystemExit(
        "ERROR: Exported app was signed with a different certificate than the "
        "certificate matched to the provisioning profile."
    )
print("Exported app signing certificate matches the provisioning profile.")
PYTHON
codesign --verify --deep --strict --verbose=2 "$SIGNED_APP"
SIGNATURE_DETAILS="$WORK_DIR/signature-details.txt"
codesign -dv --verbose=4 "$SIGNED_APP" 2>&1 | tee "$SIGNATURE_DETAILS"
EXPECTED_TEAM_ID="$(/usr/libexec/PlistBuddy -c 'Print :TeamIdentifier:0' "$PROFILE_PLIST")"
if ! grep -Fq "TeamIdentifier=$EXPECTED_TEAM_ID" "$SIGNATURE_DETAILS"; then
  echo "ERROR: App signature Team ID does not match the provisioning profile."
  exit 1
fi
while IFS= read -r -d '' FRAMEWORK; do
  codesign --verify --strict --verbose=1 "$FRAMEWORK"
done < <(find "$SIGNED_APP/Frameworks" -type d -name '*.framework' -print0 2>/dev/null || true)
test -s "$SIGNED_IPA"
echo "SIGNED_IPA_VERIFIED=$SIGNED_IPA"
echo "SIGNED IPA VALIDATION PASSED: embedded profile, bundle ID, Team ID, app signature, and nested frameworks."
