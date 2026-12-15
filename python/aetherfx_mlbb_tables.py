from __future__ import annotations

"""Strict readers/writers for the MLBB Document container and plain HeroModelSplit table.

This is intentionally narrower than a general mulonggame_table_1 decoder. It
only writes the observed, unmasked, non-dynamic HeroModelSplit format; encrypted,
masked, dynamic, or unknown layouts fail closed.
"""

from dataclasses import dataclass
import struct
from typing import Iterable, Mapping

MLBB_MAGIC = b"MLBB"
TABLE_SIGNATURE = b"$mulonggame_table_1"


class MLBBTableError(ValueError):
    """Raised for malformed or unsupported MLBB containers/tables."""


@dataclass(frozen=True, slots=True)
class MLBBContainerEntry:
    name: str
    size: int
    offset: int


@dataclass(frozen=True, slots=True)
class HeroModelSplitRow:
    skin_id: int
    reserved: int
    model_stem: str


def read_mlbb_container(data: bytes) -> tuple[tuple[MLBBContainerEntry, ...], int]:
    """Read and bounds-check the MLBB named-payload directory."""
    if len(data) < 8 or data[:4] != MLBB_MAGIC:
        raise MLBBTableError("Not an MLBB container (missing MLBB header).")
    count = struct.unpack_from("<I", data, 4)[0]
    if count == 0 or count > 100_000:
        raise MLBBTableError(f"Unreasonable MLBB container entry count: {count}.")
    pos = 8
    entries: list[MLBBContainerEntry] = []
    names: set[str] = set()
    for _ in range(count):
        if pos + 4 > len(data):
            raise MLBBTableError("Truncated MLBB directory name length.")
        name_len = struct.unpack_from("<I", data, pos)[0]
        pos += 4
        if name_len == 0 or name_len > 4096 or pos + name_len + 8 > len(data):
            raise MLBBTableError("Invalid or truncated MLBB directory entry.")
        try:
            name = data[pos:pos + name_len].decode("utf-8", errors="strict")
        except UnicodeDecodeError as exc:
            raise MLBBTableError("MLBB directory contains a non-UTF-8 name.") from exc
        pos += name_len
        size, offset = struct.unpack_from("<II", data, pos)
        pos += 8
        if name in names:
            raise MLBBTableError(f"Duplicate MLBB payload name: {name}.")
        names.add(name)
        entries.append(MLBBContainerEntry(name=name, size=size, offset=offset))
    payload_start = pos
    payload_size = len(data) - payload_start
    for entry in entries:
        if entry.offset > payload_size or entry.size > payload_size - entry.offset:
            raise MLBBTableError(f"Payload range is outside the container: {entry.name}.")
    return tuple(entries), payload_start


def read_mlbb_payload(data: bytes, name: str) -> bytes:
    entries, payload_start = read_mlbb_container(data)
    matches = [entry for entry in entries if entry.name == name]
    if len(matches) != 1:
        raise MLBBTableError(f"Expected one {name} payload, found {len(matches)}.")
    item = matches[0]
    return data[payload_start + item.offset:payload_start + item.offset + item.size]


def _read_uvarint(data: bytes, pos: int) -> tuple[int, int]:
    value = 0
    shift = 0
    while shift <= 28:
        if pos >= len(data):
            raise MLBBTableError("Truncated HeroModelSplit string length.")
        byte = data[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        if not byte & 0x80:
            return value, pos
        shift += 7
    raise MLBBTableError("HeroModelSplit string length varint is too long.")


def _write_uvarint(value: int) -> bytes:
    if value < 0 or value > 0x7FFFFFFF:
        raise MLBBTableError("HeroModelSplit string is too long.")
    out = bytearray()
    while value >= 0x80:
        out.append((value & 0x7F) | 0x80)
        value >>= 7
    out.append(value)
    return bytes(out)


def parse_hero_model_split(data: bytes) -> tuple[HeroModelSplitRow, ...]:
    """Parse the verified plain HeroModelSplit table layout (flags=0x30)."""
    prefix = TABLE_SIGNATURE + b"\x00"
    if not data.startswith(prefix) or len(data) < 29:
        raise MLBBTableError("HeroModelSplit has an invalid mulonggame_table_1 header.")
    flags = data[20]
    # Observed format uses ASCII '0' (0x30): no encryption, masks, or dynamic index.
    if flags != 0x30:
        raise MLBBTableError(
            f"Unsupported HeroModelSplit flags 0x{flags:02x}; only verified 0x30 is writable."
        )
    row_count, column_count = struct.unpack_from("<II", data, 21)
    if not 1 <= row_count <= 100_000 or column_count != 3:
        raise MLBBTableError("Unexpected HeroModelSplit row/column header.")
    pos = 29
    rows: list[HeroModelSplitRow] = []
    seen: set[int] = set()
    for _ in range(row_count):
        if pos + 8 > len(data):
            raise MLBBTableError("Truncated HeroModelSplit row header.")
        skin_id, reserved = struct.unpack_from("<II", data, pos)
        pos += 8
        name_len, pos = _read_uvarint(data, pos)
        if name_len == 0 or name_len > 4096 or pos + name_len > len(data):
            raise MLBBTableError("Invalid or truncated HeroModelSplit model stem.")
        try:
            model_stem = data[pos:pos + name_len].decode("utf-8", errors="strict")
        except UnicodeDecodeError as exc:
            raise MLBBTableError("HeroModelSplit model stem is not UTF-8.") from exc
        pos += name_len
        if skin_id <= 0 or skin_id in seen:
            raise MLBBTableError(f"Invalid or duplicate HeroModelSplit Skin ID: {skin_id}.")
        if not model_stem or any(ch in model_stem for ch in "\\\x00\r\n/"):
            raise MLBBTableError("Unsafe HeroModelSplit model stem.")
        seen.add(skin_id)
        rows.append(HeroModelSplitRow(skin_id, reserved, model_stem))
    if pos != len(data):
        raise MLBBTableError(f"Unexpected trailing HeroModelSplit bytes: {len(data) - pos}.")
    return tuple(rows)


def rewrite_hero_model_split(
    data: bytes,
    mappings: Iterable[Mapping[str, object]],
) -> bytes:
    """Clone source rows into target Skin IDs using explicit model stems.

    Existing target rows are updated; otherwise a new row is appended. When
    appending, the source row reserved value is copied; when updating, the
    existing target row reserved value is preserved. Invalid or ambiguous
    input raises before any output bytes are returned.
    """
    rows = list(parse_hero_model_split(data))
    by_id = {row.skin_id: i for i, row in enumerate(rows)}
    for mapping in mappings:
        if not isinstance(mapping, Mapping):
            raise MLBBTableError("Each model-split mapping must be an object.")
        try:
            raw_source_id = mapping["source_id"]
            raw_target_id = mapping["target_id"]
            raw_model_stem = mapping["model_stem"]
        except KeyError as exc:
            raise MLBBTableError("Each model-split mapping needs source_id, target_id, and model_stem.") from exc

        def checked_id(value: object, field_name: str) -> int:
            if isinstance(value, bool):
                raise MLBBTableError(f"HeroModelSplit {field_name} must be a positive uint32 ID.")
            if isinstance(value, int):
                parsed = value
            elif isinstance(value, str) and value.isascii() and value.isdigit():
                parsed = int(value)
            else:
                raise MLBBTableError(f"HeroModelSplit {field_name} must be a positive uint32 ID.")
            if not 1 <= parsed <= 0xFFFFFFFF:
                raise MLBBTableError(f"HeroModelSplit {field_name} must be a positive uint32 ID.")
            return parsed

        source_id = checked_id(raw_source_id, "source_id")
        target_id = checked_id(raw_target_id, "target_id")
        if source_id == target_id:
            raise MLBBTableError("HeroModelSplit source/target IDs must be distinct.")
        if not isinstance(raw_model_stem, str):
            raise MLBBTableError("The target model stem must be a string.")
        model_stem = raw_model_stem
        if (
            not model_stem
            or len(model_stem.encode("utf-8")) > 4096
            or any(ch in model_stem for ch in "\\\x00\r\n/")
            or model_stem in {".", ".."}
        ):
            raise MLBBTableError("The target model stem is empty or unsafe.")
        source_index = by_id.get(source_id)
        if source_index is None:
            raise MLBBTableError(f"HeroModelSplit source Skin ID {source_id} is not present.")
        target_index = by_id.get(target_id)
        if target_index is None:
            source = rows[source_index]
            target = HeroModelSplitRow(target_id, source.reserved, model_stem)
            by_id[target_id] = len(rows)
            rows.append(target)
        else:
            # Preserve the existing target row's opaque/reserved field.
            rows[target_index] = HeroModelSplitRow(
                target_id, rows[target_index].reserved, model_stem
            )

    output = bytearray(data[:21])
    output.extend(struct.pack("<II", len(rows), 3))
    for row in rows:
        encoded = row.model_stem.encode("utf-8")
        output.extend(struct.pack("<II", row.skin_id, row.reserved))
        output.extend(_write_uvarint(len(encoded)))
        output.extend(encoded)
    rewritten = bytes(output)
    if parse_hero_model_split(rewritten) != tuple(rows):
        raise MLBBTableError("HeroModelSplit post-write verification failed.")
    return rewritten
