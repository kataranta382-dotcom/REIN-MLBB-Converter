# MLBB public Hero and Skin ID reference sync

REIN's Heroes browser can refresh public reference IDs without replacing its
bundled skin-package catalogue.

## Providers

- **Rone Arena**: `GET https://arena.fastapicloud.dev/api/heroes?size=200&index=1&lang=en`
  supplies the numeric `hero_id` matched by exact normalized hero name.
- **MLBBDex**: `GET https://mlbbdex.com/api/v1/heroes/{slug}`
  supplies each hero's skin `id` and `name`.

## Matching and fallback

The app normalizes names by lowercasing and removing punctuation, then accepts
only one exact normalized-name match. Unknown and ambiguous names stay
unmatched; no index-based IDs or fuzzy matches are generated.

Successful responses are cached locally for up to 24 hours. The manual
**SYNC IDS** control forces a refresh. When a provider is unavailable, the
last successful cached response is used; if no cache exists, the bundled
Juancho catalogue remains usable and the UI reports the lookup failure.

## Converter safety boundary

These are **website reference IDs**. MLBBDex skin IDs are displayed alongside,
but are not copied into, the converter's verified source Skin ID Slot.
The selected Skin ID Slot and the existing +1000/+2000 script-offset
validation remain separate and unchanged. A matching catalogue name is not
proof that an external ID is compatible with a particular replacement ZIP or
the target Document bundle.

## Attribution

MLBBDex documents its community-wiki data as CC BY-SA and asks API users to
credit the source. Rone Arena is a community-maintained public API and is
unofficial; it is not affiliated with Moonton. Provider names are credited in
the UI. Review current provider terms before redistributing any synchronized
data or artwork.

## Admin website boundary

This repository contains the iOS converter and Supabase license function; it
does not contain the REIN Admin website frontend. The sync implemented here is
inside the iOS Heroes browser. Admin-panel controls or scheduled Admin-side
publication require the separate Admin repository/project and its deployment
configuration.
