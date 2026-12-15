#!/usr/bin/env python3
"""Regression tests for the verified MLBB container and HeroModelSplit codec."""
from __future__ import annotations

import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))

from aetherfx_mlbb_tables import (  # noqa: E402
    MLBBTableError,
    apply_hero_model_split_to_document,
    parse_hero_model_split,
    read_mlbb_container,
    read_mlbb_payload,
    rebuild_mlbb_container,
    rewrite_hero_model_split,
)


def varint(value: int) -> bytes:
    output = bytearray()
    while value >= 0x80:
        output.append((value & 0x7F) | 0x80)
        value >>= 7
    output.append(value)
    return bytes(output)


def make_table(rows, flags: int = 0x30) -> bytes:
    output = bytearray(b"$mulonggame_table_1\x00")
    output.append(flags)
    output.extend(struct.pack("<II", len(rows), 3))
    for skin_id, reserved, model_stem in rows:
        encoded = model_stem.encode("utf-8")
        output.extend(struct.pack("<II", skin_id, reserved))
        output.extend(varint(len(encoded)))
        output.extend(encoded)
    return bytes(output)


def make_container(payloads: dict[str, bytes]) -> bytes:
    names = list(payloads)
    directory_size = 8 + sum(4 + len(name.encode("utf-8")) + 8 for name in names)
    directory = bytearray(b"MLBB" + struct.pack("<I", len(names)))
    offset = 0
    for name in names:
        encoded = name.encode("utf-8")
        payload = payloads[name]
        directory.extend(struct.pack("<I", len(encoded)))
        directory.extend(encoded)
        directory.extend(struct.pack("<II", len(payload), offset))
        offset += len(payload)
    return bytes(directory) + b"".join(payloads[name] for name in names)


def main() -> None:
    table = make_table([
        (2271, 7, "hero_Lukas_shou_skin_high_add"),
        (2272, 8, "hero_Lukas_shou_skin01_high_add"),
    ])
    document = make_container({
        "HeroModelSplit.bytes": table,
        "HeroCostume.bytes": b"masked-dynamic-fixture",
    })
    entries, payload_start = read_mlbb_container(document)
    assert len(entries) == 2
    assert payload_start < len(document)
    assert read_mlbb_payload(document, "HeroModelSplit.bytes") == table

    rows = parse_hero_model_split(table)
    assert [(row.skin_id, row.reserved) for row in rows] == [(2271, 7), (2272, 8)]

    rewritten = rewrite_hero_model_split(table, [{
        "source_id": 2271,
        "target_id": 2272,
        "model_stem": "hero_Lukas_jiuwei_skin02_high_add",
    }])
    result_rows = parse_hero_model_split(rewritten)
    assert len(result_rows) == 2
    assert result_rows[1].skin_id == 2272
    assert result_rows[1].reserved == 8
    assert result_rows[1].model_stem == "hero_Lukas_jiuwei_skin02_high_add"

    appended = rewrite_hero_model_split(table, [{
        "source_id": 2271,
        "target_id": 2273,
        "model_stem": "hero_Lukas_jiuwei_skin02_high_add",
    }])
    appended_rows = parse_hero_model_split(appended)
    assert len(appended_rows) == 3
    assert appended_rows[-1].skin_id == 2273
    assert appended_rows[-1].reserved == 7

    # Rebuild the MLBB Document wrapper around the rewritten table and preserve
    # every unrelated payload byte-for-byte.
    synthetic_document = make_container({
        "HeroModelSplit.bytes": table,
        "HeroCostume.bytes": b"opaque HeroCostume fixture bytes",
        "BattleSystemConfig.xml": b"opaque config fixture bytes",
    })
    transformed_document = apply_hero_model_split_to_document(
        synthetic_document,
        [{
            "source_id": 2271,
            "target_id": 2273,
            "model_stem": "hero_Lukas_jiuwei_skin02_high_add",
        }],
    )
    before_entries, _ = read_mlbb_container(synthetic_document)
    after_entries, _ = read_mlbb_container(transformed_document)
    assert len(before_entries) == len(after_entries)
    transformed_rows = parse_hero_model_split(
        read_mlbb_payload(transformed_document, "HeroModelSplit.bytes")
    )
    assert transformed_rows[-1].skin_id == 2273
    assert read_mlbb_payload(transformed_document, "HeroCostume.bytes") == b"opaque HeroCostume fixture bytes"
    assert read_mlbb_payload(transformed_document, "BattleSystemConfig.xml") == b"opaque config fixture bytes"
    assert rebuild_mlbb_container(document, {"HeroModelSplit.bytes": table}) == document

    try:
        parse_hero_model_split(make_table([(2271, 0, "hero_Lukas")], flags=0x33))
    except MLBBTableError:
        pass
    else:
        raise AssertionError("Masked/dynamic table flags must fail closed.")

    try:
        rewrite_hero_model_split(table, [{
            "source_id": 9999,
            "target_id": 2273,
            "model_stem": "hero_Lukas_jiuwei_skin02_high_add",
        }])
    except MLBBTableError:
        pass
    else:
        raise AssertionError("An absent source row must fail closed.")

    print("AETHERFX MLBB TABLE CODEC TESTS PASSED")
    print("Container bounds/rebuild, row parsing, update, append, reserved-field preservation, and fail-closed flags verified.")


if __name__ == "__main__":
    main()
