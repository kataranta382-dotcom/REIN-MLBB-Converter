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
    apply_skin_scale_safe,
    apply_skin_scale_batch_safe,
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


def test_legacy_root_skin_scale_is_left_untouched():
    source = """<BattleSystemConfig>
<AModelScale><STransformationScale iTransformationID="7" fScale="1.4" /></AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 1532, 125)
    root = ET.fromstring(updated)
    model = _model_block(root)
    entries = model.findall("SSkinScale")
    assert len(entries) == 1
    assert entries[0].attrib == {"iSkinID": "1532", "fScale": "1.25"}
    assert root.find("SSkinScale").attrib == {"iSkinID": "2261", "fScale": "1"}
    assert model.find("STransformationScale").attrib["fScale"] == "1.4"
    assert added is True\n\n#!/usr/bin/env python3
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
    apply_skin_scale_safe,
    apply_skin_scale_batch_safe,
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


def test_compact_amodelscale_appends_new_skin_scale_on_existing_skin_line():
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
    assert '<SSkinScale iSkinID="2087" fScale="0.8" /><SSkinScale iSkinID="91" fScale="5.0" />' in updated


def test_leading_zero_skin_id_is_preserved():
    source = """<BattleSystemConfig><AModelScale><SSkinScale iSkinID="2087" fScale="0.8" /></AModelScale></BattleSystemConfig>"""
    updated, added = converter_bridge._set_skin_scales_xml(
        source, [{"skinID": "098", "percent": 70}]
    )
    root = ET.fromstring(updated)
    model = root.find("AModelScale")
    assert model.find("SSkinScale[@iSkinID='098']").attrib["fScale"] == "0.7"
    assert model.find("SSkinScale[@iSkinID='98']") is None
    assert added == {"098"}


def test_unrelated_existing_duplicate_ids_are_preserved():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="101511" fScale="1" />
<SSkinScale iSkinID="101511" fScale="1" />
<SSkinScale iSkinID="2087" fScale="0.8" />
</AModelScale></BattleSystemConfig>"""
    updated, added = converter_bridge._set_skin_scales_xml(
        source, [{"skinID": "1111", "percent": 312}]
    )
    root = ET.fromstring(updated)
    model = _model_block(root)
    assert len(model.findall("SSkinScale[@iSkinID='101511']")) == 2
    assert model.find("SSkinScale[@iSkinID='2087']").attrib["fScale"] == "0.8"
    assert model.find("SSkinScale[@iSkinID='1111']").attrib["fScale"] == "3.12"
    assert added == {"1111"}


def test_duplicate_skin_id_fails_closed():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="2261" fScale="1" />
<SSkinScale iSkinID="2261" fScale="0.9" />
</AModelScale></BattleSystemConfig>"""
    try:
        _set_skin_scale_xml(source, 2261, 70)
    except ValueError as exc:
        assert "Conflicting SSkinScale" in str(exc)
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


def test_new_entry_is_appended_to_same_line_as_last_skin_scale():
    source = """<BattleSystemConfig>
<AModelScale>
  <SSkinScale iSkinID="2087" fScale="0.8" />
  <STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale>
</BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 91, 500)
    assert added is True
    expected = (
        '  <SSkinScale iSkinID="2087" fScale="0.8" /> '
        '<SSkinScale iSkinID="91" fScale="5.0" />\n'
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
        diagnostic_log = root / "output" / "conversion_diagnostics.log"
        assert diagnostic_log.is_file()
        diagnostic_text = diagnostic_log.read_text(encoding="utf-8")
        assert "SAVE SIZE begin" in diagnostic_text
        assert "SAVE SIZE ZIP completed successfully" in diagnostic_text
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



def test_identical_duplicate_skin_ids_are_normalized_once():
    source = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="101511" fScale="1" />
<SSkinScale iSkinID="101511" fScale="1" />
<STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
    updated, added = _set_skin_scale_xml(source, 2261, 70)
    root = ET.fromstring(updated)
    model = _model_block(root)
    assert len(model.findall("SSkinScale[@iSkinID='101511']")) == 1
    assert len(model.findall("SSkinScale[@iSkinID='2261']")) == 1
    assert model.find("SSkinScale[@iSkinID='2261']").attrib["fScale"] == "0.7"
    assert model.find("STransformationScale").attrib["fScale"] == "1.1"
    assert added is True


def test_streaming_batch_repack_preserves_untouched_payloads():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        source = root / "Document.unity3d"
        output_root = root / "output"
        xml = """<BattleSystemConfig><AModelScale>
<SSkinScale iSkinID="101511" fScale="1" />
<SSkinScale iSkinID="101511" fScale="1" />
<STransformationScale sModelName="form_a" fScale="1.1" />
</AModelScale></BattleSystemConfig>"""
        config = base64.b64encode(xml.encode("utf-8"))
        large_asset = bytes(range(256)) * 32768
        original = [
            ("BattleSystemConfig.xml", config),
            ("large-untouched.asset", large_asset),
            ("small-untouched.asset", b"keep this exact payload"),
        ]
        source.write_bytes(_build_mlbb_document(original))
        request = [
            {"skinID": 987654321, "percent": 70, "name": "Hero One"},
            {"skinID": 987654322, "percent": 85, "name": "Hero Two"},
            {"skinID": 987654323, "percent": 125, "name": "Hero Three"},
        ]
        result = json.loads(apply_skin_scale_batch_safe(
            str(source), str(output_root), json.dumps(request)
        ))
        assert result["ok"] is True and result["verified"] is True
        assert result["entryCount"] == 3
        assert result["documentEntryCount"] == 3
        assert result["preservedUntouchedEntries"] == 2
        assert result["deduplicatedExistingIds"] == ["101511"]
        output = Path(result["output"])
        parsed_entries = _parse_mlbb_document(output.read_bytes())
        payloads = dict(parsed_entries)
        assert payloads["large-untouched.asset"] == large_asset
        assert payloads["small-untouched.asset"] == b"keep this exact payload"
        updated = ET.fromstring(base64.b64decode(payloads["BattleSystemConfig.xml"]))
        model = _model_block(updated)
        scales = {
            node.attrib["iSkinID"]: node.attrib["fScale"]
            for node in model.findall("SSkinScale")
        }
        assert scales == {
            "101511": "1",
            "987654321": "0.7",
            "987654322": "0.85",
            "987654323": "1.25",
        }
        assert len(model.findall("SSkinScale[@iSkinID='101511']")) == 1
        assert model.find("STransformationScale").attrib["fScale"] == "1.1"
        updated_xml_lines = base64.b64decode(payloads["BattleSystemConfig.xml"]).decode("utf-8").splitlines()
        request_ids = [str(item["skinID"]) for item in request]
        request_lines = {
            index + 1 for index, line in enumerate(updated_xml_lines)
            if all(f'iSkinID="{skin_id}"' in line for skin_id in request_ids)
        }
        assert len(request_lines) == 1, "New batch Skin IDs must share one physical line."
        existing_skin_line = max(
            index + 1 for index, line in enumerate(updated_xml_lines)
            if '<SSkinScale iSkinID="101511"' in line
        )
        assert request_lines == {existing_skin_line}, (
            "New batch IDs must append to the line of the final existing SSkinScale."
        )

        # An identical repeated request is idempotent; a conflicting request fails closed.
        repeat = json.loads(apply_skin_scale_batch_safe(
            str(output), str(output.parent),
            json.dumps(request + [request[0]])
        ))
        assert repeat["verified"] is True
        assert Path(repeat["output"]) == output
        try:
            apply_skin_scale_batch_safe(
                str(source), str(root / "conflict"),
                json.dumps([
                    {"skinID": 987654321, "percent": 70},
                    {"skinID": 987654321, "percent": 85},
                ])
            )
        except ValueError as exc:
            assert "Conflicting scale percentages" in str(exc)
        else:
            raise AssertionError("conflicting duplicate request IDs must fail closed")

def test_ios_safe_scale_rejects_non_mlbb_without_loading_unitypy():
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        source = root / "Document.unity3d"
        source.write_bytes(b"UnityFS" + b"not-a-real-bundle")
        output = root / "out"
        try:
            apply_skin_scale_safe(str(source), str(output), 71, 100)
        except ValueError as error:
            assert "Hindi ni-load ang UnityPy" in str(error)
        else:
            raise AssertionError("The iOS-safe scaler must reject non-MLBB containers.")
        assert not output.exists(), "Rejected input must not create output."


if __name__ == "__main__":
    test_new_skin_scale_is_added_inside_amodelscale()
    test_existing_skin_scale_updates_inside_amodelscale_without_duplicate()
    test_compact_amodelscale_appends_new_skin_scale_on_existing_skin_line()
    test_multiple_skin_selections_accumulate_in_the_same_amodelscale()
    test_all_legacy_root_skin_scales_migrate_into_one_amodelscale()
    test_legacy_root_skin_scale_is_moved_into_amodelscale()
    test_legacy_root_skin_scale_moves_inside_inline_amodelscale()
    test_leading_zero_skin_id_is_preserved()
    test_duplicate_skin_id_fails_closed()
    test_new_entry_is_after_all_skin_scales_and_before_transformations()
    test_new_entry_is_appended_to_same_line_as_last_skin_scale()
    test_identical_duplicate_skin_ids_are_normalized_once()
    test_streaming_batch_repack_preserves_untouched_payloads()
    test_ios_safe_scale_rejects_non_mlbb_without_loading_unitypy()
    test_scaled_document_is_added_to_selected_skin_output_and_zip()
    test_selected_skin_zip_contains_scaled_document_and_original_skin_files()
    print("AMODELSCALE SSkinScale REGRESSION TESTS PASSED")
