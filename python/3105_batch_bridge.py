import base64
import hashlib
import json
import plistlib
import uuid
from pathlib import Path

MAGIC = b"3105PATCH\x00"


def _fail(message):
    raise ValueError(message)


def _uuid(value):
    return str(uuid.UUID(str(value))).upper()


def inspect_v9(source_path):
    raw = Path(source_path).read_bytes()
    pos = raw.find(b"bplist00")
    if pos < 0:
        _fail("Walang binary plist metadata.")

    envelope = plistlib.loads(raw[pos:])
    package_id = _uuid(envelope["packageID"])
    key = envelope["publicContentKey"]
    encrypted = envelope["encryptedPayload"]

    if not isinstance(key, bytes) or len(key) != 32:
        _fail("Invalid v9 content key.")
    if not isinstance(encrypted, bytes) or len(encrypted) < 28:
        _fail("Invalid v9 encrypted payload.")

    return json.dumps({
        "ok": True,
        "packageID": package_id,
        "key": base64.b64encode(key).decode("ascii"),
        "encryptedPayload": base64.b64encode(encrypted).decode("ascii"),
        "aad": f"3105PATCH/v9/payload/{package_id}"
    })


def _safe_relative_path(value, label):
    if not isinstance(value, str) or not value:
        _fail(f"Invalid {label}: empty or non-string path.")
    if "\x00" in value or '\\' in value:
        _fail(f"Invalid {label}: forbidden path character.")
    path = Path(value)
    if path.is_absolute() or any(part in ("", ".", "..") for part in value.split("/")):
        _fail(f"Unsafe {label}: {value}")
    return value


def _safe_filename(value):
    if not isinstance(value, str) or not value:
        _fail("Invalid replacement filename.")
    if value in (".", "..") or "/" in value or '\\' in value or "\x00" in value:
        _fail(f"Invalid replacement filename: {value}")
    return value


def build_v3_payload(plaintext_path, payload_output_path=None):
    source = plistlib.loads(Path(plaintext_path).read_bytes())
    old = source["project"]
    package_id = _uuid(old["id"])

    bundle_ids = old.get("bundleIdentifiers", [])
    if not bundle_ids:
        _fail("Walang bundle identifier.")

    directories = []
    directory_ids = set()
    directory_targets = set()

    for item in old.get("directories", []):
        if item.get("containerKind") != "application":
            _fail("May unsupported non-application directory.")

        did = _uuid(item["id"])
        bundle = item["bundleID"]
        path = item["relativePath"]

        if did in directory_ids:
            _fail("Duplicate directory UUID.")
        directory_ids.add(did)

        path = _safe_relative_path(path, "directory path")

        target = bundle + "\0" + path
        if target in directory_targets:
            _fail(f"Duplicate directory target: {path}")
        directory_targets.add(target)

        directories.append({
            "id": did,
            "bundleID": bundle,
            "relativePath": path
        })

    rules = []
    rule_ids = set()
    targets = set()
    digests = {}
    empty_files = []

    for item in old["rules"]:
        if item.get("operation") != "replace":
            _fail("May unsupported operation sa source.")
        if item.get("containerKind") != "application":
            _fail("May unsupported non-application rule.")

        rid = _uuid(item["id"])
        bundle = item["bundleID"]
        path = item["relativePath"]
        filename = item["replacementFilename"]
        content = item["replacementData"]

        if rid in rule_ids:
            _fail("Duplicate rule UUID.")
        rule_ids.add(rid)

        path = _safe_relative_path(path, "rule path")
        filename = _safe_filename(filename)

        if not isinstance(content, bytes):
            _fail(f"Invalid replacement data: {path}")

        target = bundle + "\0" + path
        if target in targets or target in directory_targets:
            _fail(f"Duplicate target: {path}")
        targets.add(target)

        rules.append({
            "id": rid,
            "bundleID": bundle,
            "relativePath": path,
            "replacementFilename": filename,
            "replacementData": content
        })

        digests[rid] = hashlib.sha256(content).digest()

        if not content:
            empty_files.append(path)

    if len(rules) != len(old["rules"]):
        _fail("Hindi kumpleto ang rules.")

    project = {
        "id": package_id,
        "name": old["name"],
        "author": old.get("author", ""),
        "isPrivate": bool(old.get("isPrivate", False)),
        "createdAt": old["createdAt"],
        "updatedAt": old["updatedAt"],
        "bundleIdentifiers": bundle_ids,
        "directories": directories,
        "rules": rules
    }

    if len(project["name"].encode("utf-8")) > 120:
        _fail("Project name exceeds v3 limit.")
    if len(project["author"].encode("utf-8")) > 160:
        _fail("Author exceeds v3 limit.")

    payload = {
        "project": project,
        "replacementDigests": digests
    }

    payload_bytes = plistlib.dumps(
        payload,
        fmt=plistlib.FMT_BINARY
    )

    if payload_output_path is not None:
        output_path = Path(payload_output_path)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_bytes(payload_bytes)
        payload_result = {"payloadBytes": len(payload_bytes)}
    else:
        # Keep the original JSON response for any existing external callers.
        payload_result = {
            "payload": base64.b64encode(payload_bytes).decode("ascii")
        }

    return json.dumps({
        "ok": True,
        "packageID": package_id,
        **payload_result,
        "directories": len(directories),
        "rules": len(rules),
        "emptyFiles": empty_files,
        "projectName": project["name"],
        "bundleIdentifiers": bundle_ids
    })


def verify_v3_payload(payload_path, expected_package_id):
    payload = plistlib.loads(Path(payload_path).read_bytes())
    project = payload["project"]

    if _uuid(project["id"]) != _uuid(expected_package_id):
        _fail("Package ID self-check failed.")

    rules = project["rules"]
    digests = payload["replacementDigests"]

    for rule in rules:
        actual = hashlib.sha256(rule["replacementData"]).digest()
        if digests.get(rule["id"]) != actual:
            _fail("SHA-256 verification failed.")

    return json.dumps({
        "ok": True,
        "packageID": _uuid(project["id"]),
        "rules": len(rules),
        "selfVerification": "passed"
    })
