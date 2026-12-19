#!/usr/bin/env python3
"""Inspect the user's Verde reference IPA without publishing or modifying it.

The report is intentionally limited to package structure and printable runtime
identifiers. The IPA itself is downloaded by a secret-backed CI step and is
never uploaded as a build artifact.
"""
from __future__ import annotations

import hashlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import PurePosixPath

EXPECTED_SHA256 = "133a88fe6c22bb928d429a1c5ee5ac38a8c1011bf89d62b7aa65b803deddad64"
INTERESTING = re.compile(
    r"verde|skin|replace|asset.?bundle|unity|ptr|effect|slot|portrait|hero|"
    r"mesh|animat|skeleton|bone|resource|file.?id|path.?id|archive|zip|"
    r"mapping|restore|donor|target|container|split|wrapper",
    re.IGNORECASE,
)
PRINTABLE = re.compile(rb"[\x20-\x7e]{5,200}")


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit("usage: audit_verde_reference.py Verde.ipa")
    ipa_path = sys.argv[1]
    raw = open(ipa_path, "rb").read()
    digest = hashlib.sha256(raw).hexdigest()
    print(f"VERDE_IPA_SIZE={len(raw)}")
    print(f"VERDE_IPA_SHA256={digest}")
    if digest != EXPECTED_SHA256:
        raise SystemExit("Verde.ipa checksum does not match runtime-v1 release metadata.")
    if not zipfile.is_zipfile(ipa_path):
        raise SystemExit("Verde.ipa is not a readable ZIP/IPA archive.")

    with zipfile.ZipFile(ipa_path) as ipa:
        names = [item for item in ipa.namelist() if not item.endswith("/")]
        apps = sorted({name.split("/", 2)[1] for name in names if name.startswith("Payload/") and len(name.split("/", 2)) > 1})
        print("APP_BUNDLES=" + ",".join(apps))
        plist_names = [name for name in names if name.startswith("Payload/") and name.endswith(".app/Info.plist")]
        if not plist_names:
            raise SystemExit("No Payload/*.app/Info.plist found in Verde.ipa.")
        for plist_name in plist_names:
            info = plistlib.loads(ipa.read(plist_name))
            print(
                "APP_INFO="
                + repr({
                    key: info.get(key)
                    for key in ("CFBundleIdentifier", "CFBundleExecutable", "CFBundleShortVersionString", "CFBundleVersion")
                })
            )

        text_assets = [
            name for name in names
            if name.lower().endswith((".py", ".pyc", ".swift", ".h", ".m", ".mm", ".js", ".json", ".sqlite", ".db", ".zip", ".framework/info.plist"))
        ]
        print("EMBEDDED_SOURCE_OR_DATA_FILES=" + str(len(text_assets)))
        for name in text_assets[:120]:
            print("EMBEDDED_FILE=" + name)

        binaries = [
            name for name in names
            if name.lower().endswith((".dylib", ".framework"))
            or (name.count("/") >= 2 and name in {
                f"{plist_name.rsplit('/', 1)[0]}/{plistlib.loads(ipa.read(plist_name)).get('CFBundleExecutable')}"
                for plist_name in plist_names
            })
        ]
        # The main executable can have no extension; include every file with a Mach-O
        # header and every dynamic library/framework binary found inside the app.
        for name in names:
            if name in binaries:
                continue
            if name.startswith("Payload/") and name.count("/") >= 2:
                try:
                    head = ipa.read(name)[:4]
                except Exception:
                    continue
                if head in (b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca"):
                    binaries.append(name)

        print("MACHO_CANDIDATES=" + str(len(binaries)))
        priority = re.compile(
            r"loaded.?unity|zip.?reader|zip.?writer|asset.?bundle|unity.?fs|"
            r"pptr|file.?id|path.?id|cab|replace|replacement|swap|skin.?slot|"
            r"skin.?id|skin.?preview|preview.?skeleton|effect.?target|fxeffect|"
            r"fxmesh|skeleton|mesh|animation|container|split|wrapper|resource.?path|"
            r"bundle.?path|restore|donor|target|download|skin.?record|skin.?entry|"
            r"hero.?entry|skins.?page|"
            r"\.(?:swift|cpp|mm|h|c)(?:$|[ :])",
            re.IGNORECASE,
        )
        catalog_row = re.compile(r"^\d+\|[^|]+\|[^|]+\|.*;")
        nm = shutil.which("nm")
        demangler = shutil.which("swift-demangle")
        otool = shutil.which("otool")
        for name in sorted(set(binaries)):
            try:
                payload = ipa.read(name)
            except Exception:
                continue
            print(f"BINARY_SCAN={name}; bytes={len(payload)}")
            candidates = []
            seen = set()
            for item in PRINTABLE.findall(payload):
                value = item.decode("ascii", "ignore").strip()
                if not value or value in seen or not priority.search(value):
                    continue
                if len(value) > 180 or catalog_row.search(value) or value.count(";") >= 2:
                    continue
                seen.add(value)
                score = 0
                for weight, pattern in (
                    (10, r"loaded.?unity|zip.?reader|zip.?writer|asset.?bundle|unity.?fs|pptr"),
                    (8, r"replace|replacement|swap|skin.?slot|skin.?id|file.?id|path.?id|cab"),
                    (6, r"effect|preview|skeleton|mesh|animation|container|split|wrapper|resource.?path|bundle.?path"),
                    (3, r"\.(?:swift|cpp|mm|h|c)"),
                ):
                    if re.search(pattern, value, re.IGNORECASE):
                        score += weight
                candidates.append((score, value))
            candidates.sort(key=lambda item: (-item[0], item[1].casefold()))
            print(f"VERDE_FILTERED_IMPLEMENTATION_STRINGS={len(candidates)}")
            for score, value in candidates[:500]:
                print(f"VERDE_SYMBOL_STRING[{score}]={value[:180]}")

            with tempfile.NamedTemporaryFile(prefix="verde-macho-", suffix=".bin") as binary_file:
                binary_file.write(payload)
                binary_file.flush()
                if nm:
                    nm_result = subprocess.run(
                        [nm, "-nm", binary_file.name],
                        capture_output=True, text=True, check=False
                    )
                    symbol_lines = [
                        line.strip() for line in nm_result.stdout.splitlines()
                        if priority.search(line)
                    ]
                    print(f"VERDE_NM_MATCHING_SYMBOLS={len(symbol_lines)}")
                    for line in symbol_lines[:300]:
                        print("VERDE_NM_SYMBOL=" + line[:240])
                    mangled = []
                    for line in symbol_lines:
                        candidate = line.rsplit(" ", 1)[-1]
                        if candidate.startswith(("$s", "_$s")):
                            mangled.append(candidate)
                    if demangler and mangled:
                        demangled = subprocess.run(
                            [demangler, "--compact", *mangled[:120]],
                            capture_output=True, text=True, check=False
                        )
                        demangled_lines = [
                            line.strip() for line in demangled.stdout.splitlines()
                            if priority.search(line)
                        ]
                        print(f"VERDE_DEMANGLED_SYMBOLS={len(demangled_lines)}")
                        for line in demangled_lines[:300]:
                            print("VERDE_DEMANGLED=" + line[:240])
                    else:
                        print("VERDE_DEMANGLED_SYMBOLS=0")
                else:
                    print("VERDE_NM_MATCHING_SYMBOLS=0")
                if otool:
                    dependencies = subprocess.run(
                        [otool, "-L", binary_file.name],
                        capture_output=True, text=True, check=False
                    )
                    for line in dependencies.stdout.splitlines()[1:]:
                        print("VERDE_LINKED_LIBRARY=" + line.strip()[:240])
                else:
                    print("VERDE_OTOOL_AVAILABLE=0")

    print("VERDE_REFERENCE_INSPECTION=COMPLETE")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
