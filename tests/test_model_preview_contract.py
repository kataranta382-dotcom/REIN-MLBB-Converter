import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ModelPreviewContractTests(unittest.TestCase):
    def test_preview_has_geometry_only_fallback_when_material_export_fails(self):
        source = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
        start = source.index("def export_model_preview_json")
        end = source.index("\ndef run_conversion", start)
        preview = source[start:end]
        self.assertIn("from UnityPy.export.MeshExporter import export_mesh_obj", preview)
        self.assertIn("mesh_pointer.deref_parse_as_object()", preview)
        self.assertIn("obj_text = export_mesh_obj(mesh)", preview)
        self.assertIn("mesh_fallback_count += 1", preview)
        self.assertIn("m_TexEnvs as None", preview)

    def test_preview_export_is_limited_to_canonical_hero_folder(self):
        source = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
        start = source.index("def export_model_preview_json")
        end = source.index("\ndef run_conversion", start)
        preview = source[start:end]
        self.assertIn('"Art" / "ios" / "h"', preview)
        self.assertIn('hero_root.rglob("*.unity3d")', preview)
        self.assertIn("renderer.export(str(renderer_folder))", preview)
        self.assertIn('type_name != "SkinnedMeshRenderer"', preview)
        self.assertIn('"rendererType": type_name', preview)
        self.assertIn('renderer_folder.rglob("*.mtl")', preview)
        self.assertIn('"textureFileCount": texture_file_count', preview)
        self.assertIn('".png", ".jpg", ".jpeg", ".tga", ".bmp", ".tif", ".tiff", ".dds"', preview)
        self.assertNotIn("mesh.export()", preview)
        self.assertIn('"modelFiles": [entry["path"] for entry in unique_entries]', preview)
        self.assertIn('"modelEntries": unique_entries', preview)
        self.assertIn('def transform_chain(game_id)', preview)
        self.assertIn('"rotation":', preview)
        self.assertNotIn('art_root / "n"', preview)

    def test_swift_conversion_triggers_preview_export_without_invalidating_conversion(self):
        source = (ROOT / "ios/Sources/PythonConverter.swift").read_text(encoding="utf-8")
        self.assertIn("export_model_preview_json", source)
        self.assertIn("Preview failure must not invalidate an otherwise verified conversion.", source)
        self.assertNotIn('removeItem(at: outputDirectory.appendingPathComponent("conversion_diagnostics.log"))', source)

    def test_preview_ui_loads_actual_obj_files_with_scene_kit(self):
        source = (ROOT / "ios/Sources/REIN3DModelPreviewView.swift").read_text(encoding="utf-8")
        self.assertIn("import SceneKit", source)
        self.assertIn("SCNScene(url: fileURL, options: nil)", source)
        self.assertIn('manifest["modelEntries"]', source)
        self.assertIn("node.orientation = SCNQuaternion", source)
        self.assertIn(".allowsCameraControl", source)
        self.assertIn("preview_manifest.json", source)
        self.assertIn('entry["rendererType"] as? String == "SkinnedMeshRenderer"', source)
        self.assertIn("HERO MODEL PREVIEW", source)
        self.assertIn("Unrigged props and scene geometry are excluded.", source)
        self.assertIn("textureFileCount", source)
        self.assertIn("texture(s)", source)

    def test_preview_manifest_uses_paths_relative_to_preview_folder(self):
        source = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
        start = source.index("def export_model_preview_json")
        end = source.index("\ndef run_conversion", start)
        preview = source[start:end]
        self.assertIn('obj_file.relative_to(destination).as_posix()', preview)
        self.assertIn('obj_file.relative_to(destination).as_posix()', preview)
        self.assertIn('"pathFormat": "preview-relative"', preview)

    def test_preview_loader_resolves_relative_paths_and_rejects_traversal(self):
        source = (ROOT / "ios/Sources/REIN3DModelPreviewView.swift").read_text(encoding="utf-8")
        self.assertIn('path.split(separator: "/", omittingEmptySubsequences: false)', source)
        self.assertIn('$0 != ".."', source)
        self.assertIn('resolvingSymlinksInPath()', source)
        self.assertIn('fileURL.path.hasPrefix(rootPrefix)', source)

    def test_preview_ui_does_not_silently_hide_failed_export(self):
        source = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
        self.assertIn("@State private var previewStatus = \"\"", source)
        self.assertIn("previewFolderURL != nil || !previewStatus.isEmpty", source)
        self.assertIn("No preview manifest was produced.", source)
        self.assertIn('if previewFolderURL != nil {', source)


if __name__ == "__main__":
    unittest.main()
