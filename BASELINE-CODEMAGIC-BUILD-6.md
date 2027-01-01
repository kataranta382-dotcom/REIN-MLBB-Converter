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
- Latest converter-startup change: `dcedfe2d6c053e43c2cfde12f975782a17c90ffe`
- Change: removed the duplicate Swift-side ZIP preflight before conversion. The Python conversion worker retains its ZIP integrity, path-safety, nested-archive, expanded-size, and Unity-header checks.
- Build/test status: source change committed; no Codemagic build result is claimed here.
