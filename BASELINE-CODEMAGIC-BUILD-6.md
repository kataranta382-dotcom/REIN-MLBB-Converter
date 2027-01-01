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
5. Future iOS builds for this repair use Codemagic.

## Current repair branch
- Branch: `repair/build6-working-20270101`
- Conversion startup: the duplicate Swift-side ZIP walk before starting the worker was removed. ZIP integrity, path-safety, expanded-size, nested-archive, and Unity header checks remain in the Python conversion worker.
- Export options: **iOS assets ZIP**, **3105 workspace**, **.3105 patch** (default), and **Both**.
- Workspace location: `Documents/3105/Workspace/<name>`; Files sharing is already enabled in the app. The converted file hierarchy is retained and symbolic links/empty workspaces are rejected.
- Patch output: the current .3105 writer remains schema v9 and creates a ready-to-import package. New outputs use unique filenames to avoid replacing a previous patch.
- Background recovery: the selected workspace option is persisted in the pending job, restored after recovery, and recorded in conversion history. Older pending jobs and history entries remain readable.
- Regression coverage: `scripts/test_3105_workspace_exporter.swift`, `scripts/test_converter_export_contract.py`, and the source/build workflows.
- Codemagic workflow: the repair branch is included in the `rein-ios-unsigned` push trigger, and the pre-archive stage runs the export contract and workspace smoke tests.

## Validation status
- An earlier GitHub Swift source parse completed successfully on source-check run `53079728941`; that run later failed on an obsolete preflight assertion from the earlier branch revision. The assertion was corrected afterward.
- The workspace exporter smoke test was compiled and passed locally with Swift 6.2.1.
- The current branch's corrected full source-check and Codemagic build have not yet been confirmed complete.
- No new IPA is claimed. Codemagic Build 6 and its original artifact remain untouched.
