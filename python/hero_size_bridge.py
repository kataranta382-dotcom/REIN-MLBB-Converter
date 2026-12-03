"""Safely apply a uniform hero-body root scale to converted MLBB skin ZIPs."""
from __future__ import annotations

import json
import re
import zipfile
from pathlib import Path, PurePosixPath

import UnityPy

_MARKER = ".rein_hero_size.json"
_MAX_UNPACKED = 4 * 1024 * 1024 * 1024


def _key(value: str) -> str:
    value = re.sub(r"[^a-z0-9]", "", str(value).lower())
    if value.startswith("hero"):
        value = value[4:]
    return value


def _load_stock_heights() -> dict[str, float]:
    path = Path(__file__).with_name("hero_stock_heights.json")
    with path.open("r", encoding="utf-8") as stream:
        values = json.load(stream)
    return {_key(k): float(v) for k, v in values.items()}


def _safe_member(name: str) -> None:
    normalized = name.replace("\\", "/")
    relative = PurePosixPath(normalized)
    if (
        not normalized
        or relative.is_absolute()
        or any(part in ("", ".", "..") for part in relative.parts)
        or (relative.parts and relative.parts[0].endswith(":"))
    ):
        raise ValueError(f"Unsafe ZIP path: {name}")


def _find_body_root(env, hero_key: str):
    transforms = {}
    game_object_names = {}
    game_object_transforms = {}
    renderers = []

    for obj in env.objects:
        if obj.type.name == "GameObject":
            game_object_names[obj.path_id] = obj.read().m_Name
        elif obj.type.name == "Transform":
            data = obj.read()
            transforms[obj.path_id] = (obj, data)
            game_object_transforms[data.m_GameObject.path_id] = obj.path_id
        elif obj.type.name == "SkinnedMeshRenderer":
            try:
                renderers.append(obj.read().m_GameObject.path_id)
            except Exception:
                continue

    candidates = []
    for path_id, (obj, data) in transforms.items():
        if data.m_Father.path_id != 0:
            continue
        name = game_object_names.get(data.m_GameObject.path_id, "")
        if not _key(name).startswith(hero_key + "skin"):
            continue

        root_has_body = False
        for renderer_game_object_id in renderers:
            transform_id = game_object_transforms.get(renderer_game_object_id)
            visited = set()
            while transform_id is not None and transform_id not in visited:
                if transform_id == path_id:
                    root_has_body = True
                    break
                visited.add(transform_id)
                current = transforms.get(transform_id)
                if current is None:
                    break
                parent_id = current[1].m_Father.path_id
                transform_id = parent_id if parent_id else None
            if root_has_body:
                break
        if root_has_body:
            candidates.append((obj, data, name))

    if len(candidates) > 1:
        names = ", ".join(item[2] for item in candidates)
        raise ValueError(f"Multiple hero body roots found ({names}); bundle left unchanged.")
    return candidates[0] if candidates else None


def apply_hero_size(input_zip: str, output_directory: str, hero_key: str, percent: float) -> str:
    """Create a new ZIP with only the matching hero body root transforms scaled."""
    key = _key(hero_key)
    if not key:
        raise ValueError("Enter a valid hero key, for example ixia or fanny.")
    percent = float(percent)
    if not 50.0 <= percent <= 150.0:
        raise ValueError("Hero size must be between 50% and 150%.")

    stock_heights = _load_stock_heights()
    if key not in stock_heights:
        raise ValueError(f"Unknown hero key '{key}'. Use one of the 143 measured hero keys in the stock-height table.")

    source = Path(input_zip)
    if not source.is_file() or source.suffix.lower() != ".zip":
        raise ValueError("Select a converted skin ZIP archive.")
    destination_dir = Path(output_directory)
    destination_dir.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(source, "r") as archive:
        entries = archive.infolist()
        total = 0
        for info in entries:
            _safe_member(info.filename)
            total += info.file_size
            if total > _MAX_UNPACKED:
                raise ValueError("ZIP expands beyond the 4 GB safety limit.")

        marker = {}
        try:
            marker = json.loads(archive.read(_MARKER).decode("utf-8"))
        except KeyError:
            pass
        except Exception as exc:
            raise ValueError(f"Existing Hero Size reference is damaged: {exc}") from exc

        previous = marker if isinstance(marker, dict) and marker.get("hero_key") == key else {}
        baseline_records = previous.get("bundles", {})
        updated_records = {}
        patched_payloads = {}
        patched_names = []
        factor = percent / 100.0
        filename_prefix = key + "skin"

        for info in entries:
            name = info.filename
            if info.is_dir() or not name.lower().endswith(".unity3d"):
                continue
            stem = _key(PurePosixPath(name).stem)
            if not stem.startswith(filename_prefix):
                continue

            raw = archive.read(info)
            try:
                env = UnityPy.load(raw)
            except Exception:
                continue

            found = _find_body_root(env, key)
            if found is None:
                continue
            root_reader, root_data, root_name = found
            prior = baseline_records.get(name, {}) if isinstance(baseline_records, dict) else {}
            base_scale = prior.get("base_scale") if prior.get("root_name") == root_name else None
            if not (isinstance(base_scale, list) and len(base_scale) == 3):
                current = root_data.m_LocalScale
                base_scale = [float(current.x), float(current.y), float(current.z)]

            root_data.m_LocalScale.x = float(base_scale[0]) * factor
            root_data.m_LocalScale.y = float(base_scale[1]) * factor
            root_data.m_LocalScale.z = float(base_scale[2]) * factor
            root_data.save()
            rewritten = env.file.save(packer="original")

            check_env = UnityPy.load(rewritten)
            check = _find_body_root(check_env, key)
            if check is None:
                raise ValueError(f"Validation failed after scaling {name}.")
            check_data = check[1]
            actual = (check_data.m_LocalScale.x, check_data.m_LocalScale.y, check_data.m_LocalScale.z)
            expected = tuple(float(v) * factor for v in base_scale)
            if any(abs(a - b) > 0.0001 for a, b in zip(actual, expected)):
                raise ValueError(f"Scale validation failed for {name}: {actual} != {expected}")

            patched_payloads[name] = rewritten
            patched_names.append(name)
            updated_records[name] = {
                "root_name": root_name,
                "root_path_id": int(root_reader.path_id),
                "base_scale": [float(v) for v in base_scale],
            }

        if not patched_names:
            raise ValueError(
                f"No matching hero body bundles found for '{key}'. Expected filenames like hero_{key}_skin*.unity3d."
            )

        marker_payload = {
            "version": 1,
            "hero_key": key,
            "percent": percent,
            "stock_height": stock_heights[key],
            "bundles": updated_records,
        }
        output_stem = source.stem + f"_size_{int(round(percent))}pct"
        output_path = destination_dir / f"{output_stem}.zip"
        suffix = 2
        while output_path.exists():
            output_path = destination_dir / f"{output_stem}_{suffix}.zip"
            suffix += 1

        with zipfile.ZipFile(output_path, "w") as result:
            for info in entries:
                if info.filename == _MARKER:
                    continue
                payload = patched_payloads.get(info.filename)
                if payload is None:
                    payload = archive.read(info)
                result.writestr(info, payload)
            result.writestr(
                _MARKER,
                json.dumps(marker_payload, separators=(",", ":")).encode("utf-8"),
                compress_type=zipfile.ZIP_DEFLATED,
            )

    with zipfile.ZipFile(output_path, "r") as verify:
        bad = verify.testzip()
        if bad:
            output_path.unlink(missing_ok=True)
            raise ValueError(f"Output ZIP CRC validation failed at {bad}.")

    return json.dumps({
        "ok": True,
        "output": str(output_path),
        "hero_key": key,
        "percent": percent,
        "stock_height": stock_heights[key],
        "patched_count": len(patched_names),
        "patched_files": patched_names,
        "message": f"Applied {percent:g}% to {len(patched_names)} hero body bundle(s).",
    })
