#!/usr/bin/env python3
"""Regression tests for source material lighting preservation."""
from __future__ import annotations
import ast
import sys
from pathlib import Path
source_path = Path(sys.argv[1])
source = source_path.read_text(encoding="utf-8")
tree = ast.parse(source, filename=str(source_path))
function = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "normalize_ios_lighting")
module = ast.Module(body=[function], type_ignores=[])
ast.fix_missing_locations(module)
calls = {"monster": 0, "float": [], "color": []}
def normalize_monster_material(material): calls["monster"] += 1
def set_saved_float(material, name, value): calls["float"].append((name, value))
def set_saved_color(material, name, value): calls["color"].append((name, value))
namespace = {"normalize_monster_material": normalize_monster_material, "set_saved_float": set_saved_float, "set_saved_color": set_saved_color, "ColorRGBA": lambda *values: tuple(values)}
exec(compile(module, str(source_path), "exec"), namespace)
normalize = namespace["normalize_ios_lighting"]
normalize(type("Material", (), {"m_Name": "zeo_skin02"})(), "MLHero/ML_FightOutline")
assert not calls["float"] and not calls["color"], "ML_FightOutline changed source lighting"
normalize(type("Material", (), {"m_Name": "hero_zeo_skin04"})(), "MlHero/ML_NHero_L1_T2")
assert not calls["float"] and not calls["color"], "Generic hero received Lancelot values"
normalize(type("Material", (), {"m_Name": "txt_lancelot_skin"})(), "MlHero/ML_NHero_L1_T2")
assert ("_LitMult", 1.6) in calls["float"] and ("_LightScale", 2.0) in calls["float"]
normalize(type("Material", (), {"m_Name": "purple_buff"})(), "MlHero/ML_NMonster_L1_T2")
assert calls["monster"] == 1
print("PASS: source lighting preserved; Lancelot exception remains scoped; monster aliases retained.")
