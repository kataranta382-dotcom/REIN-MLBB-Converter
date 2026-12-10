#!/usr/bin/env python3
"""Regression tests for NutCracker-style AModelScale/SSkinScale placement."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from converter_bridge import _set_skin_scale_xml


def _model_block(root):
    blocks = [node for node in list(root) if node.tag == "AModelScale"]
    assert len(blocks) == 1
    return blocks[0]


def test_new_skin_scale_is_added_inside_amodelscale():
    source = """<?xml version="1.0"?>
<BattleSystemConfig>
  <AModelScale>
    <STransformationScale sModelName="hero_test" fScale="0.8" />
  </AModelScale>
</BattleSystemConfig>
"""
    updated, added = _set_skin_scale_xml(source, 2261, 70)
    root = ET.fromstring(updated)
    model = _model_block(root)
    entries = [node for node in list(model) if node.tag == "SSkinScale"]
    assert len(entries) == 1
    assert entries[0].attrib == {"iSkinID": "2261", "fScale": "0.7"}
    assert not [node for node in list(root) if node.tag == "SSkinScale"]
    assert model.find("STransformationScale").attrib["fScale"] == "0.8"
    names = [node.tag for node in list(model)]
    assert names.index("SSkinScale") < names.index("STransformationScale")
    assert added is True


def test_existing_skin_scale_updates_inside_amodelscale_without_duplicate():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
<SSkinScale iSkinID="3001" fScale="1.25" />
</AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 85)
    root = ET.fromstring(updated)
    model = _model_block(root)
    matches = [node for node in model.findall("SSkinScale") if node.attrib["iSkinID"] == "2261"]
    assert len(matches) == 1
    assert matches[0].attrib["fScale"] == "0.85"
    assert model.find("SSkinScale[@iSkinID='3001']").attrib["fScale"] == "1.25"
    assert added is False


def test_legacy_root_skin_scale_is_moved_into_amodelscale():
    source = """<BattleSystemConfig>
<AModelScale><STransformationScale iTransformationID="7" fScale="1.4" /></AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 125)
    root = ET.fromstring(updated)
    model = _model_block(root)
    matches = [node for node in model.findall("SSkinScale") if node.attrib["iSkinID"] == "2261"]
    assert len(matches) == 1
    assert matches[0].attrib["fScale"] == "1.25"
    assert not [node for node in list(root) if node.tag == "SSkinScale"]
    assert model.find("STransformationScale").attrib["fScale"] == "1.4"
    names = [node.tag for node in list(model)]
    assert names.index("SSkinScale") < names.index("STransformationScale")
    assert added is False


def test_duplicate_skin_id_fails_closed():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
<SSkinScale iSkinID="2261" fScale="0.9" />
</AModelScale></BattleSystemConfig>"""
    try:
        _set_skin_scale_xml(source, 2261, 70)
    except ValueError as exc:
        assert "Duplicate SSkinScale" in str(exc)
    else:
        raise AssertionError("duplicate Skin ID must not be silently rewritten")


def test_new_entry_is_after_all_skin_scales_and_before_transformations():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="1001" fScale="1" />
<SSkinScale iSkinID="1002" fScale="0.9" />
<STransformationScale sModelName="form_a" fScale="1.1" />
<STransformationScale sModelName="form_b" fScale="0.8" />
</AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 50)
    model = _model_block(ET.fromstring(updated))
    tags = [node.tag for node in list(model)]
    assert tags == ["SSkinScale", "SSkinScale", "SSkinScale", "STransformationScale", "STransformationScale"]
    assert model.findall("SSkinScale")[-1].attrib == {"iSkinID": "2261", "fScale": "0.5"}
    assert added is True


if __name__ == "__main__":
    test_new_skin_scale_is_added_inside_amodelscale()
    test_existing_skin_scale_updates_inside_amodelscale_without_duplicate()
    test_legacy_root_skin_scale_is_moved_into_amodelscale()
    test_duplicate_skin_id_fails_closed()
    test_new_entry_is_after_all_skin_scales_and_before_transformations()
    print("AMODELSCALE SSkinScale REGRESSION TESTS PASSED")
