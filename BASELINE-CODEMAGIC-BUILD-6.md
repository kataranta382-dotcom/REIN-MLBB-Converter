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
- ZIP startup fix: `dcedfe2d6c053e43c2cfde12f975782a17c90ffe`; removed the duplicate Swift-side ZIP walk before starting conversion. ZIP integrity, path-safety, expanded-size, nested-archive, and Unity header checks remain in the Python conversion worker.
- Export UI: four user choices matching the requested Ubud-style flow:
  - `iOS assets ZIP` — iOS assets in a ZIP file.
  - `3105 workspace` — moves the converted file tree, retaining its relative paths, to `Documents/3105/Workspace/<name>`.
  - `.3105 patch` — default selection; creates the ready-to-import schema-v9 package.
  - `Both` — creates the iOS assets ZIP and the .3105 patch from one conversion.
- The workspace folder is exposed in Files by the app's existing `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` settings. The result screen shows the Files location and includes the folder in the share sheet.
- Workspace exporter: `ios/Sources/REIN3105WorkspaceExporter.swift`; it preserves the converted hierarchy, rejects symbolic links and empty output, and avoids overwriting an earlier workspace with the same name.
- Regression coverage: `scripts/test_3105_workspace_exporter.swift`, `scripts/test_converter_export_contract.py`, and CI wiring in `.github/workflows/source-checks.yml`.

## Validation status
- GitHub Swift source parser completed successfully in source-check run `53079728941` (run #4374).
- The workspace exporter smoke test compiled and passed locally using Swift 6.2.1.
- The Python source-check job for run `53079728941` had not yet finished its live catalog-link stage at the last status check.
- No Codemagic build or new IPA is claimed yet. Build 6 remains untouched.
