#!/usr/bin/env python3
"""Static regression checks for the four supported converter export choices."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
WORKSPACE = (ROOT / "ios/Sources/REIN3105WorkspaceExporter.swift").read_text(encoding="utf-8")
WRITER = (ROOT / "ios/Sources/REIN3105PatchWriter.swift").read_text(encoding="utf-8")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)


# The UI exposes exactly the requested export formats and defaults to a patch.
for option in (
    'case iosAssetsZIP = "iOS assets ZIP"',
    'case workspace3105 = "3105 workspace"',
    'case patch3105 = ".3105 patch"',
    'case both = "Both"',
    'case patch3105: return "Default • Ready-to-import .3105 patch"',
    '@State private var selectedExportOption: REINExportOption = .patch3105',
):
    require(option in APP, f"Missing export option contract: {option}")

# ZIP and patch selection must be wired to the actual conversion call.
require(
    "createZIPOutput = option == .iosAssetsZIP || option == .both" in APP,
    "ZIP output selection is not mapped to the ZIP and Both options.",
)
require(
    "direct3105Patch = option == .patch3105 || option == .both" in APP,
    ".3105 patch selection is not mapped to Patch and Both.",
)
require(
    "createZip: createZIPOutput || makeWorkspace" in APP
    and "makePatch: direct3105Patch" in APP
    and "makeWorkspace: makeWorkspace" in APP,
    "Convert does not route the selected format to the export pipeline.",
)
require(
    "REIN3105PatchWriter.create(" in APP,
    "The .3105 output path is no longer wired to the v9 writer.",
)

# Workspace is a real Files-visible folder, not just a renamed archive.
require(
    '.appendingPathComponent("3105", isDirectory: true)' in WORKSPACE
    and '.appendingPathComponent("Workspace", isDirectory: true)' in WORKSPACE,
    "3105 workspace folder location changed.",
)
require(
    "fileManager.moveItem(at: sourceRoot, to: destination)" in WORKSPACE,
    "Converted assets are not moved into the 3105 workspace.",
)
require(
    "workspaceOutputURL.map { [$0 as Any] }" in APP
    and "workspaceOutputURL != nil" in APP,
    "Workspace folder is not shown and shared from the result panel.",
)
require(
    "workspaceOutputURL," in APP[APP.find("let recordedOutputs ="):APP.find("let outcome: String")],
    "Workspace export is not recorded in conversion history.",
)

# Keep the package format and path mapping intact.
require('private static let schemaVersion = 9' in WRITER, "3105 schema version changed.")
require('3105PATCH/v9/payload/' in WRITER, "3105 authenticated payload format changed.")

print("CONVERTER EXPORT OPTION CONTRACT TESTS PASSED")
