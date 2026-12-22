# REIN Full Mirror

## What is included

The iOS app has a REIN Mirror screen that reads a versioned HTTPS manifest.json and keeps a local copy under Documents/REINMirror. ZIP downloads are accepted only when the manifest supplies an explicit HTTPS .zip URL, a 64-character SHA-256 checksum, and a safe filename. Artwork is mirrored from explicit HTTPS image URLs. JSON records without actual package URLs remain visible as metadata-only entries.

The mirror builder at tools/build_rein_mirror.py creates a static mirror directory containing:

- manifest.json — app-readable catalog and mirrored file URLs.
- packages/<sha256>/<filename> — checksum-addressed ZIP packages.
- artwork/<sha256>.<ext> — deduplicated preview files.
- catalog/source-manifest.json — source and rights provenance.

## Build a mirror

1. Copy docs/rein-mirror-source-manifest.example.json to docs/rein-mirror-source-manifest.json and add only files that you own or have permission to redistribute.
2. For every entry containing sourceURL or previewURL, set rights to one of: authorized, permission_granted, user_owned, or public_domain.
3. Run:

    python3 tools/build_rein_mirror.py \
      --source-manifest docs/rein-mirror-source-manifest.json \
      --output-dir ./rein-mirror-public \
      --public-base-url https://YOUR-HOST.example/rein

4. Publish the contents of rein-mirror-public/ on an HTTPS static host or object-storage bucket. Preserve the path layout.
5. In REIN, open More → REIN Mirror, paste the public manifest.json URL, and press Sync Catalog. Use Mirror all verified packages + artwork to create the local offline copy.

## Source limitations

The AetherFX 4.4 audit found that its Cloud Vault bundle is session-gated and does not expose a per-skin ZIP URL in the inspected metadata schema. REIN does not reproduce AetherFX's signed-session, device-attestation, or private-key flow. An imported AetherFX metadata JSON can appear in the mirror only as metadata unless it includes a separately authorized HTTPS package URL. A skin icon or landscape image is never treated as a ZIP download link.

This is a deployable mirror client and mirror-builder pipeline; it does not provision a hosting account, bucket, service key, or source permissions. No third-party ZIPs are bundled by this change. Add actual source files only after confirming the rights and direct download URLs.
