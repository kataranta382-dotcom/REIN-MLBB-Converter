#!/usr/bin/env python3
"""Regression tests for NutCracker-style AModelScale/SSkinScale placement."""
from pathlib import Path
import base64
import json
import sys
import tempfile
import zipfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
from converter_bridge import (
    _build_mlbb_document,
    _apply_mlbb_document_scale,
    _integrate_skin_scale_document,
    apply_skin_scale_to_selected_skin_zip,
    _parse_mlbb_document,
    _set_skin_scale_xml,
)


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


def test_all_legacy_root_skin_scales_migrate_into_one_amodelscale():
    source = """<BattleSystemConfig>
<AModelScale><STransformationScale iTransformationID="7" fScale="1.4" /></AModelScale>
<SSkinScale iSkinID="71" fScale="0.59" />
<SSkinScale iSkinID="1071" fScale="4.16" />
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 1532, 331)
    root = ET.fromstring(updated)
    model = _model_block(root)
    scales = {node.attrib["iSkinID"]: node.attrib["fScale"] for node in model.findall("SSkinScale")}
    assert scales == {"71": "0.59", "1071": "4.16", "1532": "3.31"}
    assert not root.findall("SSkinScale")
    assert [node.tag for node in list(model)] == [
        "SSkinScale", "SSkinScale", "SSkinScale", "STransformationScale"
    ]
    assert added is True


def test_legacy_root_skin_scale_moves_inside_inline_amodelscale():
    source = """<BattleSystemConfig>
<AModelScale><STransformationScale iTransformationID="7" fScale="1.4" /></AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 125)
    root = ET.fromstring(updated)
    model = _model_block(root)
    entries = model.findall("SSkinScale")
    assert len(entries) == 1
    assert entries[0].attrib == {"iSkinID": "2261", "fScale": "1.25"}
    assert not root.findall("SSkinScale")
    assert model.find("STransformationScale").attrib["fScale"] == "1.4"
    assert [node.tag for node in list(model)] == ["SSkinScale", "STransformationScale"]


def test_compact_amodelscale_appends_new_skin_scale_on_own_line():
    source = """<BattleSystemConfig><AModelScale><SSkinScale iSkinID="2087" fScale="0.8" /></AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 91, 500)
    assert added is True
    root = ET.fromstring(updated)
    model = _model_block(root)
    entries = model.findall("SSkinScale")
    assert [node.attrib for node in entries] == [
        {"iSkinID": "2087", "fScale": "0.8"},
        {"iSkinID": "91", "fScale": "5.0"},
    ]
    assert 'fScale="0.8" />\n' in updated
    assert '\n\t\t<SSkinScale iSkinID="91" fScale="5.0" />\n' in updated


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


def test_new_entry_is_appended_as_own_line_immediately_after_last_skin_scale():
    source = """<BattleSystemConfig>
<AModelScale>
  <SSkinScale iSkinID="2087" fScale="0.8" />
  <STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale>
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 91, 500)
    assert added is True
    expected = (
        '  <SSkinScale iSkinID="2087" fScale="0.8" />\n'
        '  <SSkinScale iSkinID="91" fScale="5.0" />\n'
        '  <STransformationScale sModelName="form_a" fScale="1.1" />'
    )
    assert expected in updated
    assert updated.count('<SSkinScale iSkinID="91" fScale="5.0" />') == 1


def test_multiple_skin_selections_accumulate_in_the_same_amodelscale():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        document = root / "Document.unity3d"
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2087" fScale="0.8" />
<STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        encoded = base64.b64encode(xml.encode("utf-8"))
        document.write_bytes(_build_mlbb_document([("BattleSystemConfig.xml", encoded)]))

        first = json.loads(_apply_mlbb_document_scale(document, root / "scaled", 2261, 50))
        second = json.loads(_apply_mlbb_document_scale(Path(first["output"]), root / "scaled", 91, 500))
        entries = _parse_mlbb_document(Path(second["output"]).read_bytes())
        config = [payload for name, payload in entries if name == "BattleSystemConfig.xml"]
        parsed = ET.fromstring(base64.b64decode(config[0]))
        model = _model_block(parsed)
        scales = {node.attrib["iSkinID"]: node.attrib["fScale"] for node in model.findall("SSkinScale")}
        assert scales == {"2087": "0.8", "2261": "0.5", "91": "5.0"}
        assert [node.tag for node in list(model)] == [
            "SSkinScale", "SSkinScale", "SSkinScale", "STransformationScale"
        ]
        assert not parsed.findall("SSkinScale")


def test_scaled_document_is_added_to_selected_skin_output_and_zip():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        document = root / "source" / "Document.unity3d"
        document.parent.mkdir()
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="1001" fScale="1" />
<STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        encoded = base64.b64encode(xml.encode("utf-8"))
        document.write_bytes(_build_mlbb_document([("BattleSystemConfig.xml", encoded)]))

        output_root = root / "skin-output"
        art = output_root / "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d"
        art.parent.mkdir(parents=True)
        art.write_bytes(b"selected skin art")
        output_zip = root / "selected-skin.zip"
        with zipfile.ZipFile(output_zip, "w") as archive:
            archive.write(art, art.relative_to(output_root).as_posix())

        result = _integrate_skin_scale_document(document, output_root, output_zip, 2261, 50)
        target = output_root / "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/Document.unity3d"
        assert Path(result) == target
        entries = _parse_mlbb_document(target.read_bytes())
        config = [payload for name, payload in entries if name == "BattleSystemConfig.xml"]
        assert len(config) == 1
        parsed = ET.fromstring(base64.b64decode(config[0]))
        model = _model_block(parsed)
        tags = [node.tag for node in list(model)]
        assert tags == ["SSkinScale", "SSkinScale", "STransformationScale"]
        assert model.findall("SSkinScale")[-1].attrib == {"iSkinID": "2261", "fScale": "0.5"}

        with zipfile.ZipFile(output_zip) as archive:
            assert archive.testzip() is None
            assert target.relative_to(output_root).as_posix() in archive.namelist()
            assert art.relative_to(output_root).as_posix() in archive.namelist()


def test_selected_skin_zip_contains_scaled_document_and_original_skin_files():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        document = root / "source" / "Document.unity3d"
        document.parent.mkdir()
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2087" fScale="0.8" />
<STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        encoded = base64.b64encode(xml.encode("utf-8"))
        document.write_bytes(_build_mlbb_document([("BattleSystemConfig.xml", encoded)]))

        skin_zip = root / "SelectedHeroSkin.zip"
        with zipfile.ZipFile(skin_zip, "w") as archive:
            archive.writestr("com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d", b"original skin art")
            archive.writestr("preview.png", b"preview bytes")

        result = json.loads(apply_skin_scale_to_selected_skin_zip(
            str(document), str(skin_zip), str(root / "output"), 2261, 500
        ))
        assert result["ok"] is True and result["verified"] is True
        output = Path(result["output"])
        expected = "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/Document.unity3d"
        with zipfile.ZipFile(output, "r") as archive:
            assert archive.testzip() is None
            assert archive.read(expected)
            assert archive.read("com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d") == b"original skin art"
            assert archive.read("preview.png") == b"preview bytes"
            entries = _parse_mlbb_document(archive.read(expected))
            config = [payload for name, payload in entries if name == "BattleSystemConfig.xml"]
            parsed = ET.fromstring(base64.b64decode(config[0]))
            model = _model_block(parsed)
            assert [node.tag for node in list(model)] == [
                "SSkinScale", "SSkinScale", "STransformationScale"
            ]
            assert model.findall("SSkinScale")[-1].attrib == {
                "iSkinID": "2261", "fScale": "5.0"
            }



def test_leading_zero_skin_id_slot_is_preserved():
    xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2087" fScale="0.8" />
</AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(xml, "098", 70)
    model = _model_block(ET.fromstring(updated))
    assert model.findall("SSkinScale")[-1].attrib == {"iSkinID": "098", "fScale": "0.7"}
    assert added is True

    with tempfile.TemporaryDirectory() as temporary:
        base = Path(temporary)
        document = base / "Document.unity3d"
        encoded = base64.b64encode(xml.encode("utf-8"))
        document.write_bytes(_build_mlbb_document([("BattleSystemConfig.xml", encoded)]))
        result = json.loads(_apply_mlbb_document_scale(document, base / "out", "098", 70))
        assert result["skinID"] == "098"
        entries = _parse_mlbb_document(Path(result["output"]).read_bytes())
        payload = [value for name, value in entries if name == "BattleSystemConfig.xml"][0]
        saved_root = ET.fromstring(base64.b64decode(payload))
        saved_model = _model_block(saved_root)
        assert any(node.attrib.get("iSkinID") == "098" for node in saved_model.findall("SSkinScale"))



def test_document_conversion_keeps_leading_zero_skin_id_slot():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        document = root / "Document.unity3d"
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2087" fScale="0.8" />
</AModelScale></BattleSystemConfig>"""
        encoded = base64.b64encode(xml.encode("utf-8"))
        document.write_bytes(_build_mlbb_document([("BattleSystemConfig.xml", encoded)]))

        output_root = root / "skin-output"
        art = output_root / "com.mobile.legends/Documents/dragon2017/Assets/Art/ios/hero.unity3d"
        art.parent.mkdir(parents=True)
        art.write_bytes(b"skin art")
        output_zip = root / "selected-skin.zip"
        with zipfile.ZipFile(output_zip, "w") as archive:
            archive.write(art, art.relative_to(output_root).as_posix())

        _integrate_skin_scale_document(document, output_root, output_zip, "0098", 70)
        target = output_root / "com.mobile.legends/Documents/dragon2017/Assets/Document/ios/Document.unity3d"
        entries = _parse_mlbb_document(target.read_bytes())
        config = [payload for name, payload in entries if name == "BattleSystemConfig.xml"]
        parsed = ET.fromstring(base64.b64decode(config[0]))
        model = _model_block(parsed)
        assert model.find("SSkinScale[@iSkinID='0098']") is not None
        with zipfile.ZipFile(output_zip) as archive:
            assert archive.testzip() is None
            packaged = archive.read(target.relative_to(output_root).as_posix())
            packaged_entries = _parse_mlbb_document(packaged)
            packaged_xml = [payload for name, payload in packaged_entries if name == "BattleSystemConfig.xml"][0]
            assert _model_block(ET.fromstring(base64.b64decode(packaged_xml))).find("SSkinScale[@iSkinID='0098']") is not None


if __name__ == "__main__":
    test_leading_zero_skin_id_slot_is_preserved()
    test_new_skin_scale_is_added_inside_amodelscale()
    test_existing_skin_scale_updates_inside_amodelscale_without_duplicate()
    test_compact_amodelscale_appends_new_skin_scale_on_own_line()
    test_multiple_skin_selections_accumulate_in_the_same_amodelscale()
    test_all_legacy_root_skin_scales_migrate_into_one_amodelscale()
    test_legacy_root_skin_scale_is_moved_into_amodelscale()
    test_legacy_root_skin_scale_moves_inside_inline_amodelscale()
    test_duplicate_skin_id_fails_closed()
    test_new_entry_is_after_all_skin_scales_and_before_transformations()
    test_scaled_document_is_added_to_selected_skin_output_and_zip()
    test_selected_skin_zip_contains_scaled_document_and_original_skin_files()
    test_document_conversion_keeps_leading_zero_skin_id_slot()
    print("AMODELSCALE SSkinScale REGRESSION TESTS PASSED")
