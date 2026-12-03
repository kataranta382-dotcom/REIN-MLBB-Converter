"""Safely apply a uniform hero-body root scale to converted MLBB skin ZIPs."""
from __future__ import annotations

import gc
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



def _q_multiply(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx,
            aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz)


def _q_rotate(q, v):
    x, y, z, w = q
    vx, vy, vz = v
    tx, ty, tz = 2*(y*vz-z*vy), 2*(z*vx-x*vz), 2*(x*vy-y*vx)
    return (vx+w*tx+y*tz-z*ty, vy+w*ty+z*tx-x*tz, vz+w*tz+x*ty-y*tx)


def _world_transform(path_id, transforms, cache, visiting=None):
    if path_id in cache:
        return cache[path_id]
    if visiting is None:
        visiting = set()
    if path_id in visiting:
        raise ValueError("Cycle detected in hero Transform hierarchy.")
    visiting.add(path_id)
    item = transforms.get(path_id)
    if item is None:
        raise ValueError(f"Missing Transform {path_id} in hero hierarchy.")
    d = item[1]
    p, s, q = d.m_LocalPosition, d.m_LocalScale, d.m_LocalRotation
    lp, ls = (float(p.x), float(p.y), float(p.z)), (float(s.x), float(s.y), float(s.z))
    lq = (float(q.x), float(q.y), float(q.z), float(q.w))
    parent_id = d.m_Father.path_id
    if parent_id and parent_id in transforms:
        pp, ps, pq = _world_transform(parent_id, transforms, cache, visiting)
        rp = _q_rotate(pq, tuple(lp[i]*ps[i] for i in range(3)))
        result = (tuple(pp[i]+rp[i] for i in range(3)),
                  tuple(ps[i]*ls[i] for i in range(3)), _q_multiply(pq, lq))
    else:
        result = (lp, ls, lq)
    visiting.remove(path_id)
    cache[path_id] = result
    return result


def _measure_head_height(env, root_reader, hero_key):
    transforms, names, go_to_transform = {}, {}, {}
    for obj in env.objects:
        if obj.type.name == "GameObject":
            names[obj.path_id] = obj.read().m_Name
        elif obj.type.name == "Transform":
            d = obj.read()
            transforms[obj.path_id] = (obj, d)
            go_to_transform[d.m_GameObject.path_id] = obj.path_id
    root_id = root_reader.path_id
    candidates = []
    for go_id, transform_id in go_to_transform.items():
        name = _key(names.get(go_id, ""))
        if not (name.startswith("bip001") and name.endswith("head")):
            continue
        current, seen = transform_id, set()
        while current and current not in seen:
            if current == root_id:
                candidates.append((name, transform_id))
                break
            seen.add(current)
            item = transforms.get(current)
            if item is None:
                break
            current = item[1].m_Father.path_id
    exact = [item for item in candidates if item[0] == "bip001head"]
    if len(exact) == 1:
        head_id = exact[0][1]
    elif len(candidates) == 1:
        head_id = candidates[0][1]
    else:
        raise ValueError(f"Could not identify one Bip001 Head bone below '{hero_key}' root; found {len(candidates)}.")
    cache = {}
    root_y = _world_transform(root_id, transforms, cache)[0][1]
    head_y = _world_transform(head_id, transforms, cache)[0][1]
    height = float(head_y-root_y)
    if not 0.05 <= height <= 10.0:
        raise ValueError(f"Measured head-bone height {height:.4f} is outside the valid range for '{hero_key}'.")
    return height


def _baseline_scale(root_data, prior):
    base = prior.get("base_scale") if isinstance(prior, dict) else None
    if isinstance(base, list) and len(base) == 3:
        return [float(v) for v in base]
    s = root_data.m_LocalScale
    return [float(s.x), float(s.y), float(s.z)]

def detect_hero_keys(input_zip: str) -> str:
    """Detect supported hero keys from Unity bundle filenames in a ZIP."""
    source = Path(input_zip)
    if not source.is_file() or source.suffix.lower() != ".zip":
        raise ValueError("Select a converted skin ZIP archive.")
    stock_keys = _load_stock_heights()
    found = set()
    with zipfile.ZipFile(source, "r") as archive:
        for info in archive.infolist():
            _safe_member(info.filename)
            if info.is_dir() or not info.filename.lower().endswith(".unity3d"):
                continue
            stem = _key(PurePosixPath(info.filename).stem)
            for key in stock_keys:
                if stem.startswith(key + "skin"):
                    found.add(key)
    keys = sorted(found)
    return json.dumps({"ok": True, "hero_keys": keys})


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
        filename_prefix = key + "skin"
        matching_infos = []
        primary_infos = []

        # The main body bundle supplies the stock-height calibration. LOD add-ons
        # inherit the same factor so their meshes stay aligned with the body.
        for info in entries:
            name = info.filename
            if info.is_dir() or not name.lower().endswith(".unity3d"):
                continue
            stem = _key(PurePosixPath(name).stem)
            if not stem.startswith(filename_prefix):
                continue
            try:
                env = UnityPy.load(archive.read(info))
                found_root = _find_body_root(env, key)
            except Exception:
                gc.collect()
                continue
            if found_root is not None:
                matching_infos.append(info)
                suffix = stem[len(filename_prefix):]
                if not suffix.endswith("add"):
                    primary_infos.append(info)
            del found_root, env
            gc.collect()

        if not matching_infos:
            raise ValueError(f"No matching hero body bundles found for '{key}'. Expected filenames like hero_{key}_skin*.unity3d.")
        if len(primary_infos) != 1:
            raise ValueError(f"Expected one main body bundle for '{key}', found {len(primary_infos)}. Keep only the target skin's main body bundle and its LOD add-ons in this ZIP.")

        primary_info = primary_infos[0]
        primary_env = UnityPy.load(archive.read(primary_info))
        primary_root = _find_body_root(primary_env, key)
        if primary_root is None:
            raise ValueError(f"Could not re-open the main body root in {primary_info.filename}.")
        primary_reader, primary_data, _ = primary_root
        prior_primary = baseline_records.get(primary_info.filename, {}) if isinstance(baseline_records, dict) else {}
        primary_base_scale = _baseline_scale(primary_data, prior_primary)
        current_scale_y = float(primary_data.m_LocalScale.y)
        if abs(current_scale_y) < 1e-8:
            raise ValueError("The main hero body root has a zero Y scale.")
        measured_current_height = _measure_head_height(primary_env, primary_reader, key)
        measured_baseline_height = measured_current_height * primary_base_scale[1] / current_scale_y
        del primary_env, primary_root, primary_reader, primary_data
        gc.collect()
        if measured_baseline_height <= 0:
            raise ValueError("Could not derive the main hero's baseline head-bone height.")
        target_height = stock_heights[key] * (percent / 100.0)
        factor = target_height / measured_baseline_height
        if not 0.05 <= factor <= 20.0:
            raise ValueError(f"Calculated root scale factor {factor:.4f} is outside the safe range. Bundle/stock reference mismatch.")

        updated_records, patched_names = {}, []
        output_stem = source.stem + f"_size_{int(round(percent))}pct"
        output_path = destination_dir / f"{output_stem}.zip"
        suffix = 2
        while output_path.exists():
            output_path = destination_dir / f"{output_stem}_{suffix}.zip"
            suffix += 1

        # Stream each modified bundle directly into the output ZIP. Keeping every
        # rewritten Unity bundle in a dictionary caused large peak memory use on iOS.
        with zipfile.ZipFile(output_path, "w") as result:
            for info in entries:
                if info.filename == _MARKER:
                    continue
                if info not in matching_infos:
                    result.writestr(info, archive.read(info))
                    continue

                name = info.filename
                env = UnityPy.load(archive.read(info))
                found = _find_body_root(env, key)
                if found is None:
                    raise ValueError(f"Body root disappeared during processing: {name}.")
                root_reader, root_data, root_name = found
                prior = baseline_records.get(name, {}) if isinstance(baseline_records, dict) else {}
                base_scale = _baseline_scale(root_data, prior)
                root_data.m_LocalScale.x = base_scale[0] * factor
                root_data.m_LocalScale.y = base_scale[1] * factor
                root_data.m_LocalScale.z = base_scale[2] * factor
                root_data.save()
                rewritten = env.file.save(packer="original")

                check_env = UnityPy.load(rewritten)
                check = _find_body_root(check_env, key)
                if check is None:
                    raise ValueError(f"Validation failed after scaling {name}.")
                check_scale = check[1].m_LocalScale
                actual = (check_scale.x, check_scale.y, check_scale.z)
                expected = tuple(v * factor for v in base_scale)
                if any(abs(a-b) > 0.0001 for a,b in zip(actual, expected)):
                    raise ValueError(f"Scale validation failed for {name}: {actual} != {expected}")
                result.writestr(info, rewritten)
                updated_records[name] = {
                    "root_name": root_name,
                    "root_path_id": int(root_reader.path_id),
                    "base_scale": [float(v) for v in base_scale],
                }
                patched_names.append(name)
                del check_env, env, found, root_reader, root_data, rewritten
                gc.collect()

            marker_payload = {
                "version": 1,
                "hero_key": key,
                "percent": percent,
                "stock_height": stock_heights[key],
                "measured_baseline_head_height": measured_baseline_height,
                "target_head_height": target_height,
                "root_scale_factor": factor,
                "bundles": updated_records,
            }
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
        "measured_baseline_head_height": measured_baseline_height,
        "target_head_height": target_height,
        "root_scale_factor": factor,
        "patched_count": len(patched_names),
        "patched_files": patched_names,
        "message": f"Applied {percent:g}% to {len(patched_names)} hero body bundle(s).",
    })
