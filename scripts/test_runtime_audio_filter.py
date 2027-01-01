#!/usr/bin/env python3
from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile
from pathlib import Path, PurePosixPath
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from patch_runtime_converter import patch_converter_file, DISCOVER_OLD, COPY_OLD


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="rein_runtime_audio_patch_") as temporary:
        root = Path(temporary)
        runtime_file = root / "mlbb_ios_converter.py"
        runtime_file.write_text(
            "from pathlib import Path\n"
            "import shutil\n"
            + DISCOVER_OLD
            + "\n"
            + "class Stats:\n"
            + "    copied_files = 0\n"
            + "class Converter:\n"
            + "    stats = Stats()\n"
            + COPY_OLD,
            encoding="utf-8",
        )
        assert patch_converter_file(runtime_file) is True
        patched = runtime_file.read_text(encoding="utf-8")
        compile(patched, str(runtime_file), "exec")
        assert "_is_audio_source_path" in patched
        assert "_is_convertible_unity_bundle" in patched
        assert "opaque .unity3d resource/stream companions" in patched
        assert patch_converter_file(runtime_file) is False  # idempotent

        start = patched.index("def _is_audio_source_path")
        end = patched.index("class Converter")
        namespace = {
            "Path": Path,
            "PurePosixPath": PurePosixPath,
            "ConversionError": RuntimeError,
        }
        exec(patched[start:end], namespace)
        discover = namespace["discover_unity_files"]
        audio_filter = namespace["_is_audio_source_path"]
        is_bundle = namespace["_is_convertible_unity_bundle"]
        source = root / "input"
        payloads = {
            "Assets/Art/hero.unity3d": b"UnityFS" + b"hero-bundle",
            "Assets/UI/ui.unity3d": b"UnityWeb" + b"ui-bundle",
            "Assets/Art/opaque_stream.unity3d": b"opaque MLBB stream bytes",
            "Assets/Audio/Android/bgm.unity3d": b"UnityFS" + b"audio-bundle",
            "Assets/Audio-iOS-BNK/voice.unity3d": b"raw BNK-like payload",
        }
        for relative, payload in payloads.items():
            item = source / relative
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(payload)
        found = {p.relative_to(source).as_posix() for p in discover(source)}
        assert found == {"Assets/Art/hero.unity3d", "Assets/UI/ui.unity3d"}, found

        # The bridge's validated index must skip a second recursive scan.
        manifest_path = root / "validated-unity-index.json"
        records = []
        for relative in sorted(found):
            item = source / relative
            stat_info = item.stat()
            records.append({
                "path": relative,
                "size": stat_info.st_size,
                "mtimeNs": stat_info.st_mtime_ns,
            })
        manifest_path.write_text(
            json.dumps({"schemaVersion": 1, "root": str(source.resolve()), "files": records}),
            encoding="utf-8",
        )
        previous_manifest = os.environ.get("REIN_UNITY_BUNDLE_MANIFEST")
        os.environ["REIN_UNITY_BUNDLE_MANIFEST"] = str(manifest_path)
        try:
            with patch.object(Path, "rglob", side_effect=AssertionError("duplicate recursive scan was called")):
                indexed = {p.relative_to(source).as_posix() for p in discover(source)}
            assert indexed == found, indexed

            # Reject Windows-style path separators in the validated manifest.
            bad_records = [dict(record) for record in records]
            bad_records[0]["path"] = r"Assets\Art\hero.unity3d"
            manifest_path.write_text(
                json.dumps({"schemaVersion": 1, "root": str(source.resolve()), "files": bad_records}),
                encoding="utf-8",
            )
            try:
                discover(source)
            except RuntimeError as exc:
                assert "unsafe path" in str(exc)
            else:
                raise AssertionError("Backslash path in the Unity manifest was accepted")

            # Restore the valid manifest before stale-file detection.
            manifest_path.write_text(
                json.dumps({"schemaVersion": 1, "root": str(source.resolve()), "files": records}),
                encoding="utf-8",
            )

            # Refuse to convert a bundle that changed after preflight.
            changed = source / "Assets/Art/hero.unity3d"
            changed.write_bytes(changed.read_bytes() + b"changed")
            try:
                discover(source)
            except RuntimeError as exc:
                assert "changed after preflight" in str(exc)
            else:
                raise AssertionError("Changed Unity bundle was accepted from a stale manifest")
        finally:
            if previous_manifest is None:
                os.environ.pop("REIN_UNITY_BUNDLE_MANIFEST", None)
            else:
                os.environ["REIN_UNITY_BUNDLE_MANIFEST"] = previous_manifest

        assert is_bundle(source / "Assets/Art/hero.unity3d")
        assert not is_bundle(source / "Assets/Art/opaque_stream.unity3d")

        # Execute the actual patched copy method: Audio .unity3d and BNK files
        # must be copied unchanged, while Art .unity3d remains a conversion job.
        class_start = patched.index("class Converter:")
        method_start = patched.index("    def _copy_non_unity", class_start)
        method_end = patched.find("\n    def ", method_start + 5)
        method_source = patched[method_start:method_end]
        def path_with_ios_segments(path: Path) -> Path:
            return Path(*("ios" if part.lower() == "android" else part for part in path.parts))
        namespace = {"Path": Path, "shutil": shutil, "path_with_ios_segments": path_with_ios_segments, "_is_audio_source_path": audio_filter, "_is_convertible_unity_bundle": is_bundle}
        exec("class DummyConverter:\n" + method_source, namespace)
        dummy = namespace["DummyConverter"]()
        dummy.stats = SimpleNamespace(copied_files=0)
        copied = root / "copied"
        (source / "Assets/Audio/Android/bgm.unity3d").write_bytes(b"raw audio bundle")
        (source / "Assets/Audio/Android/voice.bnk").write_bytes(b"raw BNK")
        dummy._copy_non_unity(source, copied)
        assert (copied / "Assets/Audio/ios/bgm.unity3d").read_bytes() == b"raw audio bundle"
        assert (copied / "Assets/Audio/ios/voice.bnk").read_bytes() == b"raw BNK"
        assert (copied / "Assets/Art/opaque_stream.unity3d").read_bytes() == b"opaque MLBB stream bytes"
        assert not (copied / "Assets/Art/hero.unity3d").exists()
        assert dummy.stats.copied_files == 4

        print("PRIVATE RUNTIME AUDIO FILTER TESTS PASSED")


if __name__ == "__main__":
    main()
