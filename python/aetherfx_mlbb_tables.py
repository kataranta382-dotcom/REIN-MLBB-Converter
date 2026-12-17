from __future__ import annotations

"""Strict readers/writers for MLBB Document containers and verified table subsets.

This is intentionally narrower than a general mulonggame_table_1 decoder. It
writes the observed plain HeroModelSplit format and the outer 0x33 indexed-row
envelope used by production HeroCostume; opaque fields remain byte-preserved.
Unknown or unsupported layouts fail closed.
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


def rebuild_mlbb_container(
    data: bytes,
    replacements: Mapping[str, bytes],
) -> bytes:
    """Rebuild a contiguous MLBB payload directory, preserving untouched payloads.

    The writer rejects containers with gaps, overlaps, or unreferenced trailing
    bytes rather than discarding unknown data. All offsets and sizes are
    recalculated after the selected payloads are replaced.
    """
    if not isinstance(replacements, Mapping) or not replacements:
        raise MLBBTableError("At least one named MLBB payload replacement is required.")
    if any(not isinstance(name, str) or not isinstance(payload, bytes)
           for name, payload in replacements.items()):
        raise MLBBTableError("MLBB replacements must map text names to bytes payloads.")
    entries, payload_start = read_mlbb_container(data)
    entry_names = {entry.name for entry in entries}
    unknown = sorted(set(replacements) - entry_names)
    if unknown:
        raise MLBBTableError("Replacement payload names are absent from the container: " + ", ".join(unknown))

    original_payload_size = len(data) - payload_start
    cursor = 0
    payloads: list[tuple[str, bytes]] = []
    for entry in entries:
        if entry.offset != cursor:
            raise MLBBTableError(
                "Cannot rewrite this MLBB container safely: payload ranges contain a gap or overlap."
            )
        payload = data[
            payload_start + entry.offset:payload_start + entry.offset + entry.size
        ]
        payload = replacements.get(entry.name, payload)
        if len(payload) > 0xFFFFFFFF:
            raise MLBBTableError(f"Replacement payload is too large: {entry.name}.")
        payloads.append((entry.name, payload))
        cursor += entry.size
    if cursor != original_payload_size:
        raise MLBBTableError(
            "Cannot rewrite this MLBB container safely: unreferenced trailing payload bytes exist."
        )

    directory = bytearray(MLBB_MAGIC + struct.pack("<I", len(entries)))
    next_offset = 0
    for name, payload in payloads:
        encoded_name = name.encode("utf-8")
        if not encoded_name or len(encoded_name) > 4096:
            raise MLBBTableError(f"Invalid MLBB payload name: {name!r}.")
        if next_offset > 0xFFFFFFFF or len(payload) > 0xFFFFFFFF - next_offset:
            raise MLBBTableError("Rebuilt MLBB container exceeds uint32 offset limits.")
        directory.extend(struct.pack("<I", len(encoded_name)))
        directory.extend(encoded_name)
        directory.extend(struct.pack("<II", len(payload), next_offset))
        next_offset += len(payload)

    rebuilt = bytes(directory) + b"".join(payload for _, payload in payloads)
    verified_entries, verified_start = read_mlbb_container(rebuilt)
    if len(verified_entries) != len(entries):
        raise MLBBTableError("Rebuilt MLBB container entry count changed.")
    for (name, expected_payload), verified_entry in zip(payloads, verified_entries):
        if verified_entry.name != name:
            raise MLBBTableError("Rebuilt MLBB container entry order/name changed.")
        actual = rebuilt[
            verified_start + verified_entry.offset:
            verified_start + verified_entry.offset + verified_entry.size
        ]
        if actual != expected_payload:
            raise MLBBTableError(f"Rebuilt MLBB payload verification failed: {name}.")
    return rebuilt


def apply_hero_model_split_to_document(
    document: bytes,
    mappings: Iterable[Mapping[str, object]],
) -> bytes:
    """Apply explicit HeroModelSplit mappings to a Document MLBB container."""
    current = read_mlbb_payload(document, "HeroModelSplit.bytes")
    rewritten_table = rewrite_hero_model_split(current, mappings)
    rebuilt = rebuild_mlbb_container(
        document, {"HeroModelSplit.bytes": rewritten_table}
    )
    # Final independent readback of the named table after rebuilding the outer container.
    parse_hero_model_split(read_mlbb_payload(rebuilt, "HeroModelSplit.bytes"))
    return rebuilt

@dataclass(frozen=True, slots=True)
class IndexedTable033Row:
    """One byte-preserved row from a 0x33 indexed GameTable."""

    key: int
    payload: bytes


@dataclass(frozen=True, slots=True)
class IndexedTable033:
    """Verified outer layout for MLBB GameTables using the 0x33 index footer.

    The row payload remains opaque. This codec understands only the indexed
    directory and row boundaries; it deliberately does not decode the table's
    97-column HeroCostume field schema.
    """

    column_count: int
    prefix: bytes
    rows: tuple[IndexedTable033Row, ...]


def parse_indexed_table_033(data: bytes) -> IndexedTable033:
    """Parse the verified 0x33 indexed-row envelope without decoding fields.

    Observed production layout:
      * normal mulonggame header: signature, flag, row count, column count
      * byte 29: absolute offset of the footer
      * first 33 bytes after byte 29: table-specific pre-row metadata
      * row records: opaque variable-length byte spans
      * footer: (row_count * 8, row_count), then (row key, row offset) pairs

    Offsets are relative to byte 29. Unknown row bytes are never interpreted.
    """
    if not isinstance(data, bytes) or len(data) < 62:
        raise MLBBTableError("Indexed 0x33 table is truncated.")
    if not data.startswith(TABLE_SIGNATURE + b"\x00"):
        raise MLBBTableError("Indexed table has an invalid mulonggame_table_1 signature.")
    if data[20] != 0x33:
        raise MLBBTableError(
            f"Unsupported indexed table flag 0x{data[20]:02x}; only verified 0x33 is supported."
        )

    row_count, column_count = struct.unpack_from("<II", data, 21)
    footer_offset = struct.unpack_from("<I", data, 29)[0]
    if not 1 <= row_count <= 100_000:
        raise MLBBTableError(f"Unreasonable indexed table row count: {row_count}.")
    if not 1 <= column_count <= 4096:
        raise MLBBTableError(f"Unreasonable indexed table column count: {column_count}.")
    if footer_offset < 62 or footer_offset > len(data):
        raise MLBBTableError("Indexed table footer offset is outside the payload.")

    expected_footer_size = 8 * (row_count + 1)
    if len(data) - footer_offset != expected_footer_size:
        raise MLBBTableError(
            "Indexed table footer size does not match the declared row count."
        )
    footer_bytes, footer_rows = struct.unpack_from("<II", data, footer_offset)
    if footer_bytes != row_count * 8 or footer_rows != row_count:
        raise MLBBTableError("Indexed table footer descriptor disagrees with its header.")

    index: list[tuple[int, int]] = []
    seen_keys: set[int] = set()
    previous_offset = -1
    for index_number in range(row_count):
        key, offset = struct.unpack_from("<II", data, footer_offset + 8 + index_number * 8)
        if key == 0 or key in seen_keys:
            raise MLBBTableError(f"Indexed table has a zero or duplicate row key: {key}.")
        if offset < 33 or offset <= previous_offset:
            raise MLBBTableError("Indexed table row offsets are invalid or not strictly increasing.")
        if offset >= footer_offset - 29:
            raise MLBBTableError("Indexed table row offset points into or beyond the footer.")
        seen_keys.add(key)
        previous_offset = offset
        index.append((key, offset))

    first_offset = index[0][1]
    prefix_end = 29 + first_offset
    if prefix_end > footer_offset:
        raise MLBBTableError("Indexed table pre-row metadata overlaps the footer.")
    rows: list[IndexedTable033Row] = []
    for index_number, (key, offset) in enumerate(index):
        end_offset = (
            index[index_number + 1][1]
            if index_number + 1 < len(index)
            else footer_offset - 29
        )
        if end_offset <= offset:
            raise MLBBTableError(f"Indexed table row {key} is empty or overlaps another row.")
        start = 29 + offset
        end = 29 + end_offset
        payload = data[start:end]
        if not payload:
            raise MLBBTableError(f"Indexed table row {key} is empty.")
        rows.append(IndexedTable033Row(key=key, payload=payload))

    return IndexedTable033(
        column_count=column_count,
        prefix=data[:prefix_end],
        rows=tuple(rows),
    )


def rebuild_indexed_table_033(table: IndexedTable033) -> bytes:
    """Rebuild a 0x33 indexed table while retaining every opaque row byte."""
    if not isinstance(table, IndexedTable033):
        raise MLBBTableError("A parsed IndexedTable033 instance is required.")
    if not table.rows or len(table.rows) > 100_000:
        raise MLBBTableError("Indexed table needs between 1 and 100000 rows.")
    prefix = bytearray(table.prefix)
    if (
        len(prefix) < 62
        or not prefix.startswith(TABLE_SIGNATURE + b"\x00")
        or prefix[20] != 0x33
    ):
        raise MLBBTableError("Indexed table prefix is invalid or unsupported.")

    seen: set[int] = set()
    output = prefix
    rebuilt_index: list[tuple[int, int]] = []
    for row in table.rows:
        if not isinstance(row, IndexedTable033Row):
            raise MLBBTableError("Indexed table rows must use IndexedTable033Row.")
        if isinstance(row.key, bool) or not isinstance(row.key, int) or not 1 <= row.key <= 0xFFFFFFFF:
            raise MLBBTableError("Indexed table row keys must be positive uint32 values.")
        if row.key in seen:
            raise MLBBTableError(f"Indexed table contains duplicate row key {row.key}.")
        if not isinstance(row.payload, bytes) or not row.payload:
            raise MLBBTableError(f"Indexed table row {row.key} has an empty or invalid payload.")
        seen.add(row.key)
        offset = len(output) - 29
        if offset > 0xFFFFFFFF:
            raise MLBBTableError("Indexed table exceeds uint32 row-offset limits.")
        rebuilt_index.append((row.key, offset))
        output.extend(row.payload)

    footer_offset = len(output)
    if footer_offset > 0xFFFFFFFF:
        raise MLBBTableError("Indexed table footer offset exceeds uint32 limits.")
    row_count = len(rebuilt_index)
    struct.pack_into("<I", output, 21, row_count)
    struct.pack_into("<I", output, 29, footer_offset)
    output.extend(struct.pack("<II", row_count * 8, row_count))
    for key, offset in rebuilt_index:
        output.extend(struct.pack("<II", key, offset))

    rebuilt = bytes(output)
    verified = parse_indexed_table_033(rebuilt)
    if verified.column_count != table.column_count:
        raise MLBBTableError("Indexed table column count changed during rebuild.")
    if verified.rows != table.rows:
        raise MLBBTableError("Indexed table post-write row verification failed.")
    return rebuilt


def clone_indexed_table_033_row(
    data: bytes,
    source_id: int | str,
    target_id: int | str,
) -> bytes:
    """Clone a verified indexed row under a new key, or replace an existing key.

    The source row is copied byte-for-byte. No 97-column field values, strings,
    or model references are guessed or edited. Existing target row position is
    retained; a missing target row is appended to the indexed table.
    """
    def checked_id(value: int | str, field_name: str) -> int:
        if isinstance(value, bool):
            raise MLBBTableError(f"{field_name} must be a positive uint32 Skin ID.")
        if isinstance(value, int):
            parsed = value
        elif isinstance(value, str) and value.isascii() and value.isdigit():
            parsed = int(value)
        else:
            raise MLBBTableError(f"{field_name} must be a positive uint32 Skin ID.")
        if not 1 <= parsed <= 0xFFFFFFFF:
            raise MLBBTableError(f"{field_name} must be a positive uint32 Skin ID.")
        return parsed

    source_key = checked_id(source_id, "source_id")
    target_key = checked_id(target_id, "target_id")
    if source_key == target_key:
        raise MLBBTableError("Indexed row clone requires distinct source and target IDs.")

    parsed = parse_indexed_table_033(data)
    source_rows = [row for row in parsed.rows if row.key == source_key]
    if len(source_rows) != 1:
        raise MLBBTableError(
            f"Indexed source row {source_key} must exist exactly once; found {len(source_rows)}."
        )
    source_payload = source_rows[0].payload
    target_positions = [
        index for index, row in enumerate(parsed.rows) if row.key == target_key
    ]
    if len(target_positions) > 1:
        raise MLBBTableError(f"Indexed target row {target_key} is ambiguous.")

    rows = list(parsed.rows)
    if target_positions:
        target_position = target_positions[0]
        rows[target_position] = IndexedTable033Row(target_key, source_payload)
    else:
        rows.append(IndexedTable033Row(target_key, source_payload))

    rebuilt = rebuild_indexed_table_033(
        IndexedTable033(
            column_count=parsed.column_count,
            prefix=parsed.prefix,
            rows=tuple(rows),
        )
    )
    verified = parse_indexed_table_033(rebuilt)
    verified_by_key = {row.key: row.payload for row in verified.rows}
    if verified_by_key.get(source_key) != source_payload:
        raise MLBBTableError("Indexed source row changed during clone.")
    if verified_by_key.get(target_key) != source_payload:
        raise MLBBTableError("Indexed target row did not match the cloned source bytes.")
    return rebuilt


def probe_hero_costume_row_clone_in_document(
    document: bytes,
    source_id: int | str,
    target_id: int | str,
) -> bytes:
    """Research-only envelope probe; not a deployment-ready HeroCostume writer.

    This copies one opaque row payload under a different index key and proves
    container/index preservation only. The 97 HeroCostume fields are not
    decoded or remapped, including skin-specific internal names and references.
    Never deploy this output as an AetherFX skin replacement.
    """
    source_payload = read_mlbb_payload(document, "HeroCostume.bytes")
    rewritten_payload = clone_indexed_table_033_row(
        source_payload, source_id=source_id, target_id=target_id
    )
    rebuilt = rebuild_mlbb_container(
        document, {"HeroCostume.bytes": rewritten_payload}
    )
    verified_payload = read_mlbb_payload(rebuilt, "HeroCostume.bytes")
    verified_rows = parse_indexed_table_033(verified_payload)
    source_key = int(source_id)
    target_key = int(target_id)
    rows_by_key = {row.key: row.payload for row in verified_rows.rows}
    if rows_by_key.get(source_key) != rows_by_key.get(target_key):
        raise MLBBTableError("Rebuilt Document HeroCostume source/target rows do not match.")
    return rebuilt

