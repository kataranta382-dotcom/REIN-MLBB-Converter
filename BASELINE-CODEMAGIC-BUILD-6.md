# REIN-MLBB-Converter — Baseline Record

## Authoritative baseline

- Platform: Codemagic
- Build: 6 (user-designated baseline)
- Build URL: https://codemagic.io/app/6b2ec20074d3476e3cb1a1df/build/6b32746a2ec2fb6a1d469e60
- App ID: `6b2ec20074d3476e3cb1a1df`
- Build ID: `6b32746a2ec2fb6a1d469e60`
- Apple artifact shown in Codemagic: 119.94 MB (IPA; user-provided screenshot)

## Rules for future work

1. Treat Codemagic Build 6 as the user-approved baseline.
2. Preserve the Build 6 source and artifact; do not overwrite or replace it.
3. Future iOS builds should run through Codemagic.
4. Restore or modify features only on a separate working branch, retaining existing NutCracker, Custom Skins, replacement-skin mappings, artwork, and download links wherever supported by the baseline source.
5. Limit the requested repair scope to the converter's Convert, Create ZIP, and Create 3105 functions only. Do not change unrelated screens, tabs, catalogs, license behavior, or assets.
6. Use the source revision below as the Build 6 baseline revision supplied by the user. Keep all repairs on a separate working branch.

## Build 6 source revision

- Commit SHA: `ab18a7bc2296af3e92ad2abfc4f9ab234ac0f243`
- Commit URL: https://github.com/kataranta382-dotcom/REIN-MLBB-Converter/commit/ab18a7bc2296af3e92ad2abfc4f9ab234ac0f243
- Commit title: Add regression coverage for NutCracker custom skin imports
- Commit date: 2026-12-28
- Branch: `feature/rein-skins-3-nutcracker-20261227` (GitHub confirms this branch currently points exactly to the SHA above)
- Verification: the named GitHub branch head equals this exact SHA. The commit adds NutCracker custom-skin regression checks (65 custom groups, 142 targets, 141 HTTPS ZIP targets).

## User-confirmed Build 6 features

- NutCracker tab is already present in Codemagic Build 6 and is working correctly.
- Preserve the Build 6 NutCracker tab, its existing catalog, replacement mappings, artwork, and download behavior as-is.
- Do not replace the working Build 6 NutCracker implementation with an older branch implementation or rebuild it unnecessarily. Future changes must be additive and regression-tested against this baseline.
