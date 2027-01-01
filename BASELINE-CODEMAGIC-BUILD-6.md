# REIN-MLBB-Converter — Codemagic Build 6 baseline

## Authoritative baseline
- Platform: Codemagic
- Build: 6 (user-designated baseline)
- Build URL: https://codemagic.io/app/6b2ec20074d3476e3cb1a1df/build/6b32746a2ec2fb6a1d469e60
- Build ID: `6b32746a2ec2fb6a1d469e60`
- Baseline source revision supplied by the user: `ab18a7bc2296af3e92ad2abfc4f9ab234ac0f243`
- Baseline source branch: `feature/rein-skins-3-nutcracker-20261227`

## Hard preservation rules
1. Build 6 already contains the working NutCracker tab. Preserve it, its catalog, replacement mappings, artwork, and download behavior unchanged.
2. Do not replace or reimplement NutCracker from an older branch.
3. Keep all repair work on this separate branch; do not overwrite Build 6 or its source revision.
4. The requested repair scope is limited to the converter's **Convert**, **Create ZIP**, and **Create 3105** functions. Do not change unrelated tabs, catalogs, license behavior, or assets.
5. Future iOS release builds should use Codemagic.

## Current repair branch
- Branch: `repair/build6-working-20270101`
- ZIP startup change: `dcedfe2d6c053e43c2cfde12f975782a17c90ffe`
- Export UI: four choices matching the requested Ubud-style flow:
  - `iOS assets ZIP` — iOS assets in a ZIP file.
  - `3105 workspace` — preserves the converted folder hierarchy under `Documents/3105/Workspace/<name>`; the app's existing Files-sharing settings expose this folder under On My iPhone.
  - `.3105 patch` — default selection; creates the ready-to-import schema-v9 package.
  - `Both` — creates the iOS ZIP and the .3105 patch from the same conversion.
- Workspace export helper: `ios/Sources/REIN3105WorkspaceExporter.swift`; it preserves file paths, rejects symbolic links and empty output, and avoids overwriting an earlier workspace with the same name.
- Regression tests: `scripts/test_3105_workspace_exporter.swift` and `scripts/test_converter_export_contract.py`.
- The converter still performs ZIP integrity, path-safety, expanded-size, nested-archive, and Unity header checks in its Python worker; only the duplicate Swift-side ZIP walk before starting the worker was removed.

## Validation status
- Swift source parsing passed in GitHub source-check run `53079728941` for the repair branch.
- The 3105 workspace exporter smoke test compiled and passed locally with Swift 6.2.1.
- The full Python source-check job was still running its live catalog-link checks at the last status read.
- No Codemagic build or new IPA is claimed yet. Build 6 remains untouched.
