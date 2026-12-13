#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
converter = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
admin = (ROOT / "ios/Admin/REINAdminApp.swift").read_text(encoding="utf-8")
publish = (ROOT / "supabase/functions/admin-publish-update/index.ts").read_text(encoding="utf-8")
public_update = (ROOT / "supabase/functions/public-app-update/index.ts").read_text(encoding="utf-8")
project = (ROOT / "project.yml").read_text(encoding="utf-8")
plist = (ROOT / "ios/Info.plist").read_text(encoding="utf-8")

assert "AppUpdateGate {" in converter
assert "LicenseGate { ConverterView() }" in converter
assert "public-app-update" in converter
assert 'minimumVersion = "minimum_version"' in converter
assert 'downloadURL = "download_url"' in converter
assert "interactiveDismissDisabled(true)" in converter
assert "installedBuild < release.build" in converter
assert 'url.scheme?.lowercased() == "https"' in converter

assert "UpdateManagerPanel" in admin
assert "Minimum required version is automatically set to this release version for every user and device." in admin
assert "Direct HTTPS link to the signed IPA" in admin
assert "minimum_version: version" in publish
assert "Number.isSafeInteger(build)" in publish
assert "download_url" in publish
assert '.select("version, build, minimum_version, download_url, release_notes")' in public_update

assert "REINAdmin:" in project
assert "package: Supabase" in project
assert "<string>1.2.0</string>" in plist
assert "<string>123456759</string>" in plist

print("REIN APP UPDATE, GLOBAL MINIMUM VERSION, ADMIN TARGET AND RELEASE CONTRACTS PASSED")
