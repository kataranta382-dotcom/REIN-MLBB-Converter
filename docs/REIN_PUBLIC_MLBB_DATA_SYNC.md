# REIN public MLBB data downloader

The AetherFX workspace includes an in-app public data downloader backed by the documented read-only MLBBDex JSON API.

## Public endpoints used

- /api/v1/heroes — hero index
- /api/v1/heroes/{slug} — detailed hero profiles, skills, skins, stats and available artwork references
- /api/v1/heroes/{slug}/builds — ranked builds by role/rank
- /api/v1/items — item catalogue
- /api/v1/emblems — role emblems
- /api/v1/spells — battle spells
- /api/v1/rankings — hero ranked statistics
- /api/v1/skins?limit=100 — latest released skins

The sync stores the resulting nine requested JSON filenames beneath the app's Documents/AetherFXData folder and provides an offline ZIP export. It fetches the detailed profile and ranked-build endpoints in small batches. Failed per-hero requests are left out of the downloaded record counts rather than filled with guessed data.

## Dataset boundaries

| File | Result |
|---|---|
| mlbb_build_items.json | Item catalogue plus per-hero ranked build records |
| mlbb_emblems_2026.json | Public role emblems and battle spells; not an AetherFX private preset export |
| mlbb_fx_vault.json | Versioned `rein.aetherfx.fx-vault` schema/template; shows `official_export_required` until an authorized export is imported |
| mlbb_heroes_with_icons.json | Hero index and detailed profiles with available artwork references |
| mlbb_hero_best_combos.json | Availability marker only; no public ally-team synergy endpoint was verified |
| mlbb_hero_skill_icons.json | Skill metadata and any icon URLs actually returned by the source; missing icons are not generated |
| mlbb_hero_statistics.json | Ranked statistics with source measurement metadata |
| mlbb_hero_wiki_assets.json | Hero, skin, portrait, illustration and artwork metadata; no MLBB game injection IDs are inferred |
| mlbb_role_icons.json | Role-emblem artwork references, not claimed to be AetherFX's own role-icon pack |

## Attribution and licensing

MLBB Dex states that wiki-derived text and data are CC BY-SA and require attribution and share-alike terms. Its build analysis and written commentary are MIT-licensed. Hero, skin, item artwork and game names remain subject to their respective rights holders. Each exported dataset carries its provider, source, license/attribution note and sync timestamp; the ZIP also includes mlbb_public_data_manifest.json.

## Not implemented

- No AetherFX Cloud Vault session, key-signature, device attestation or authenticated endpoint is copied or bypassed.
- No private FX Vault presets are fabricated.
- No hero ally-combo records are inferred from enemy counters.
- No skill icon URLs, ZIP URLs, defSid, replaceSid or game injection IDs are invented.
- Public profile and metadata records do not mean that a skin ZIP is downloadable. The existing ZIP downloader continues to require an explicit HTTPS ZIP source and validates each downloaded archive before conversion.

The official AetherFX 4.4 catalog remains importable through the existing JSON importer when the user has an authorized official export.

## FX Vault JSON contract and app integration

The generated `mlbb_fx_vault.json` is an envelope with `schema_version`, `dataset`, `source`, `synced_at`, `status` and a `data` object. The initial `data` object uses `format: "rein.aetherfx.fx-vault"`, `format_version: 1`, `status: "official_export_required"`, an empty `effects` array, and a list of required fields. This is a schema template, not a claim that AetherFX presets were extracted.

The AetherFX settings screen now includes a dedicated FX Vault importer/list. It accepts an authorized JSON export containing effect collections (for example `effects`, `fx`, `vfx`, `presets`, or equivalent nested records), displays hero/skin IDs, effect category, game version and asset paths, and saves the imported JSON under Documents/AetherFXData. A package download action is exposed only when an effect record contains an explicit valid HTTPS download URL. Downloaded files are saved under Documents/AetherFXDownloads and are not injected into game files.

Expected effect record fields:

- `hero_id`, `skin_id`, `effect_name`, `category`
- `asset_paths` (one or more source paths)
- `package_url` (optional direct HTTPS file URL)
- `game_version`, `source`, and `notes` (where supplied)

The importer does not infer missing IDs, asset paths, compatibility or download URLs. The private Cloud Vault transport remains out of scope; only an export obtained through the official AetherFX app/account can populate the private catalog.
