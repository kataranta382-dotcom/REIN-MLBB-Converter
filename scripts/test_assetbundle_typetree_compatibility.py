#!/usr/bin/env python3
"""Regression tests for the narrowly scoped UnityPy AssetBundle metadata workaround."""

from converter_bridge import _assetbundle_trailing_data_compatibility


class FakeObjectReader:
    def __init__(self, class_id=142, byte_size=2304, error=None):
        self.class_id = class_id
        self.byte_size = byte_size
        self.error = error or "Expected to read 2304 bytes, but only read 2072 bytes"
        self.calls = []

    def parse_as_object(self, node=None, check_read=True):
        self.calls.append(check_read)
        if check_read:
            raise ValueError(self.error)
        return {"metadata": "parsed"}


def run():
    messages = []
    original = FakeObjectReader.parse_as_object

    # The exact observed 232-byte under-read is tolerated for AssetBundle
    # metadata, and only for the duration of the conversion context.
    reader = FakeObjectReader()
    with _assetbundle_trailing_data_compatibility(messages.append, FakeObjectReader):
        result = reader.parse_as_object()
        assert result == {"metadata": "parsed"}
        assert reader.calls == [True, False]
    assert FakeObjectReader.parse_as_object is original
    assert len(messages) == 1 and "232-byte" in messages[0]

    # Other Unity object types remain strict.
    reader = FakeObjectReader(class_id=23)
    try:
        with _assetbundle_trailing_data_compatibility(object_reader_class=FakeObjectReader):
            reader.parse_as_object()
    except ValueError as exc:
        assert str(exc) == "Expected to read 2304 bytes, but only read 2072 bytes"
    else:
        raise AssertionError("non-AssetBundle under-read was incorrectly accepted")
    assert reader.calls == [True]

    # Larger metadata gaps and unrelated ValueErrors are not suppressed.
    for byte_size, error in (
        (2304, "Expected to read 2304 bytes, but only read 2047 bytes"),
        (2304, "unsupported AssetBundle metadata"),
    ):
        reader = FakeObjectReader(byte_size=byte_size, error=error)
        try:
            with _assetbundle_trailing_data_compatibility(object_reader_class=FakeObjectReader):
                reader.parse_as_object()
        except ValueError as exc:
            assert str(exc) == error
        else:
            raise AssertionError(f"unsafe error was incorrectly accepted: {error}")
        assert reader.calls == [True]

    # A mismatched exception size is also rejected even if the gap is small.
    reader = FakeObjectReader(byte_size=2304, error="Expected to read 2200 bytes, but only read 2072 bytes")
    try:
        with _assetbundle_trailing_data_compatibility(object_reader_class=FakeObjectReader):
            reader.parse_as_object()
    except ValueError:
        pass
    else:
        raise AssertionError("mismatched expected size was incorrectly accepted")
    assert reader.calls == [True]

    print("AssetBundle TypeTree compatibility regression tests passed.")


if __name__ == "__main__":
    run()
