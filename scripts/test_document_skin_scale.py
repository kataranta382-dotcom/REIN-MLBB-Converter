#!/usr/bin/env python3
"""Regression tests for BattleSystemConfig SSkinScale placement."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from converter_bridge import _set_skin_scale_xml


def test_new_skin_scale_is_nested_in_amodelscale():
    source = """<?xml version="1.0"?>
<root>
  <AModelScale>
    <STransformationScale sModelName="hero_test" fScale="0.8" />
  </AModelScale>
</root>
"""
    updated, added = _set_skin_scale_xml(source, 2261, 70)
    root = ET.fromstring(updated)
    model_scale = root.find("AModelScale")
    assert model_scale is not None
    entries = model_scale.findall("SSkinScale")
    assert len(entries) == 1
    assert entries[0].attrib == {"iSkinID": "2261", "fScale": "0.7"}
    assert added is True


def test_existing_skin_scale_is_updated_without_duplicate():
    source = """<root><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
</AModelScale></root>"""
    updated, added = _set_skin_scale_xml(source, 2261, 85)
    entries = ET.fromstring(updated).findall(".//SSkinScale")
    assert len(entries) == 1
    assert entries[0].attrib["fScale"] == "0.85"
    assert added is False


def test_duplicate_skin_id_fails_closed():
    source = """<root><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
<SSkinScale iSkinID="2261" fScale="0.9" />
</AModelScale></root>"""
    try:
        _set_skin_scale_xml(source, 2261, 70)
    except ValueError as exc:
        assert "Duplicate SSkinScale" in str(exc)
    else:
        raise AssertionError("duplicate Skin ID must not be silently rewritten")


if __name__ == "__main__":
    test_new_skin_scale_is_nested_in_amodelscale()
    test_existing_skin_scale_is_updated_without_duplicate()
    test_duplicate_skin_id_fails_closed()
    print("DOCUMENT SSkinScale REGRESSION TESTS PASSED")
