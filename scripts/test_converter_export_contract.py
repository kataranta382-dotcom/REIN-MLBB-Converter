#!/usr/bin/env python3
"""Static regression checks for the four supported converter export choices."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = (ROOT / "ios/Sources/REINConverterApp.swift").read_text(encoding="utf-8")
WORKSPACE = (ROOT / "ios/Sources/REIN3105WorkspaceExporter.swift").read_text(encoding="utf-8")
BACKGROUND = (ROOT / "ios/Sources/REINBackgroundConversion.swift").read_text(encoding="utf-8")
HISTORY = (ROOT / "ios/Sources/REINProductivityServices.swift").read_text(encoding="utf-8")
BRIDGE = (ROOT / "python/converter_bridge.py").read_text(encoding="utf-8")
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
    'case .patch3105: return "Default • Ready-to-import .3105 patch"',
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
require("selectExportOption(.both)" in APP[APP.find("private func startNextQueuedConversion"):APP.find("private func convert(")],
        "Queued conversions do not select their ZIP plus .3105 output format.")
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

# Background recovery must preserve workspace selection and keep old saved jobs readable.
require("makeWorkspace: makeWorkspace" in APP, "The selected workspace option is not persisted in the recovery job.")
require("let makeWorkspace: Bool" in BACKGROUND, "Background job is missing the workspace output flag.")
require("makeWorkspace = try values.decodeIfPresent(Bool.self, forKey: .makeWorkspace) ?? false" in BACKGROUND,
        "Legacy pending jobs without a workspace flag are not backward compatible.")
require("REIN3105WorkspaceExporter.export(" in BACKGROUND,
        "Background recovery does not create the requested 3105 workspace.")
require("workspacePath" in BACKGROUND and "workspaceOutputURL = recovered.2" in APP,
        "Background recovery does not restore the workspace result in the UI.")
require("workspaceOutputURL = URL(fileURLWithPath: workspacePath, isDirectory: true)" in APP,
        "Recovered workspace notification does not restore the folder URL.")
require("var makeWorkspace: Bool?" in HISTORY and "self.makeWorkspace = makeWorkspace" in HISTORY,
        "Conversion history does not retain the workspace export choice.")
require("if entry.makeWorkspace == true" in APP,
        "Retrying a workspace history entry does not restore workspace export mode.")
retry_start = APP.find("private func retryHistoryConversion")
retry_end = APP.find("private var conversionQueuePanel", retry_start)
retry_section = APP[retry_start:retry_end]
require(
    "createZip: createZIPOutput || entry.makeWorkspace == true" in retry_section
    and "makeWorkspace: entry.makeWorkspace == true" in retry_section,
    "Retrying a workspace history entry does not pass the workspace output flag to the conversion worker.",
)

# Keep the package format and path mapping intact.
require('private static let schemaVersion = 9' in WRITER, "3105 schema version changed.")
require('3105PATCH/v9/payload/' in WRITER, "3105 authenticated payload format changed.")

# Conversion preparation uses cheap ZIP signatures, not full archive opens
# for every Unity bundle, and removes empty placeholders during staging once.
require("def looks_like_zip(path: Path) -> bool:" in BRIDGE and "stream.read(4)" in BRIDGE,
        "Nested ZIP discovery no longer uses the fast signature check.")
require('b"PK\\x03\\x04"' in BRIDGE and 'b"PK\\x05\\x06"' in BRIDGE,
        "The local ZIP signatures are missing from fast nested archive discovery.")
require("empty_unity_companions" in BRIDGE and "Skipped zero-byte Unity companion during extraction" in BRIDGE,
        "Empty Unity companions are not filtered during archive extraction.")
require("Skipped zero-byte Unity companion during folder staging" in BRIDGE,
        "Empty Unity companions are not filtered during folder staging.")
run_conversion = BRIDGE[BRIDGE.find("def run_conversion("):]
require("_stage_without_empty_unity_companions(" not in run_conversion,
        "Conversion still performs a redundant full-tree cleanup/copy pass.")
require("TIMING input preparation total:" in run_conversion,
        "Conversion input preparation timing diagnostics were removed.")

print("CONVERTER EXPORT OPTION CONTRACT TESTS PASSED")
