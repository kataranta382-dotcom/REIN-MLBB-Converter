# REIN Admin iOS

Separate iOS admin client for REIN licenses and release publishing.

## Supabase setup
1. Create a Supabase project.
2. Run `supabase/migrations/202612080001_rein_admin.sql` in the SQL Editor.
3. Create an admin user in Supabase Auth (email/password).
4. Insert that user's UUID into `public.rein_admins`.
5. Deploy the Edge Functions listed below. Every function must validate the caller JWT and check `rein_admins` before using the service role key.

Required Edge Function contracts (POST unless noted):
- `admin-dashboard` -> `{active_licenses, expired_licenses, registered_devices, latest_version}`
- `admin-list-licenses` -> array of `{id,label,masked_key,status}`
- `admin-create-license` accepts `{label,expires_in_days}`, returns `{license_key}`. Generate a cryptographically random key; store only SHA-256 hash.
- `admin-revoke-license` accepts `{license_id}`
- `admin-publish-update` accepts `{version,build,download_url,minimum_version,release_notes}`

Do not expose the Supabase service-role key in the iOS app or repository. The app stores only the project URL and publishable/anon key, which are client-safe when RLS and Edge Function authorization are configured correctly.
