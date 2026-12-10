#!/usr/bin/env python3
"""Regression tests for direct BattleSystemConfig SSkinScale placement."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from converter_bridge import _set_skin_scale_xml


def test_new_skin_scale_is_direct_root_child_not_amodelscale():
    source = """<?xml version="1.0"?>
<BattleSystemConfig>
  <AModelScale>
    <STransformationScale sModelName="hero_test" fScale="0.8" />
  </AModelScale>
</BattleSystemConfig>
"""
    updated, added = _set_skin_scale_xml(source, 2261, 70)
    root = ET.fromstring(updated)
    entries = [node for node in list(root) if node.tag == "SSkinScale"]
    assert len(entries) == 1
    assert entries[0].attrib == {"iSkinID": "2261", "fScale": "0.7"}
    assert root.find("AModelScale/STransformationScale") is not None
    assert added is True


def test_existing_nested_skin_scale_is_moved_to_direct_root_and_updated():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
<SSkinScale iSkinID="3001" fScale="1.25" />
</AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 85)
    root = ET.fromstring(updated)
    direct = [node for node in list(root) if node.tag == "SSkinScale"]
    assert len(direct) == 1
    assert direct[0].attrib == {"iSkinID": "2261", "fScale": "0.85"}
    assert root.find("AModelScale/SSkinScale").attrib == {"iSkinID": "3001", "fScale": "1.25"}
    assert added is False


def test_existing_direct_skin_scale_updates_without_duplicate():
    source = """<BattleSystemConfig>
<SSkinScale iSkinID="2261" fScale="1" />
<STransformationScale iTransformationID="7" fScale="1.4" />
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 125)
    root = ET.fromstring(updated)
    entries = [node for node in list(root) if node.tag == "SSkinScale"]
    assert len(entries) == 1
    assert entries[0].attrib["fScale"] == "1.25"
    assert root.find("STransformationScale").attrib["fScale"] == "1.4"
    assert added is False


def test_duplicate_skin_id_fails_closed():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
</AModelScale><SSkinScale iSkinID="2261" fScale="0.9" /></BattleSystemConfig>"""
    try:
        _set_skin_scale_xml(source, 2261, 70)
    except ValueError as exc:
        assert "Duplicate SSkinScale" in str(exc)
    else:
        raise AssertionError("duplicate Skin ID must not be silently rewritten")


if __name__ == "__main__":
    test_new_skin_scale_is_direct_root_child_not_amodelscale()
    test_existing_nested_skin_scale_is_moved_to_direct_root_and_updated()
    test_existing_direct_skin_scale_updates_without_duplicate()
    test_duplicate_skin_id_fails_closed()
    print("DIRECT ROOT SSkinScale REGRESSION TESTS PASSED")
