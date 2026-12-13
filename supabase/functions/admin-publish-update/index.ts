import { requireAdmin, json, preflight, audit } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { db, actorID } = auth;
  const body = await req.json().catch(() => ({}));
  const version = String(body.version ?? "").trim().slice(0, 32);
  const build = Number(body.build);
  const downloadURL = String(body.download_url ?? "").trim();
  // Enforce the newly published version globally for every installed app.
  const minimumVersion = version;
  const releaseNotes = String(body.release_notes ?? "").slice(0, 5000);
  try { if (new URL(downloadURL).protocol !== "https:") throw new Error(); } catch { return json({ error: "A valid HTTPS IPA URL is required" }, 400); }
  if (!/^\d+\.\d+\.\d+$/.test(version) || !Number.isInteger(build) || build < 1) return json({ error: "Invalid version or build number" }, 400);
  const { error: clearError } = await db.from("rein_app_releases").update({ is_latest: false }).eq("is_latest", true);
  if (clearError) return json({ error: "Could not update release pointer" }, 500);
  const { data, error } = await db.from("rein_app_releases").insert({ version, build, download_url: downloadURL, minimum_version: minimumVersion, release_notes: releaseNotes, is_latest: true }).select("id").single();
  if (error) return json({ error: "Could not publish release" }, 500);
  await audit(db, actorID, "release.published", data.id, { version, build });
  return json({ success: true, release_id: data.id });
});