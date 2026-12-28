#!/usr/bin/env bash
set -euo pipefail

: "${SUPABASE_ACCESS_TOKEN:?Set SUPABASE_ACCESS_TOKEN in the Codemagic secret group}"
: "${SUPABASE_SERVICE_ROLE_KEY:?Set SUPABASE_SERVICE_ROLE_KEY in the Codemagic secret group}"
: "${REIN_CATALOG_LINK_SECRET:?Set REIN_CATALOG_LINK_SECRET in the Codemagic secret group}"
: "${SUPABASE_URL:=https://lilrcrtxkiefvdbrxozl.supabase.co}"
: "${SUPABASE_PROJECT_REF:=lilrcrtxkiefvdbrxozl}"

if [[ "${#REIN_CATALOG_LINK_SECRET}" -lt 32 ]]; then
  echo "REIN_CATALOG_LINK_SECRET must contain at least 32 characters." >&2
  exit 1
fi

export SUPABASE_URL
echo "Uploading private REIN catalog package to Supabase Storage..."
python3 scripts/package_private_catalog.py --upload

echo "Setting the server-side HMAC secret..."
npx --yes supabase@latest secrets set \
  "REIN_CATALOG_LINK_SECRET=$REIN_CATALOG_LINK_SECRET" \
  --project-ref "$SUPABASE_PROJECT_REF"

echo "Deploying the license-gated REIN catalog function..."
npx --yes supabase@latest functions deploy rein-catalog \
  --project-ref "$SUPABASE_PROJECT_REF" \
  --no-verify-jwt

echo "Private REIN catalog deployment steps completed."
