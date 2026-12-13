import { requireAdmin, json, preflight, audit } from "../_shared/admin.ts";

Deno.serve(async (req) => {
  const options = preflight(req);
  if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = await requireAdmin(req);
  if (auth instanceof Response) return auth;
  const { db, actorID } = auth;

  const body = await req.json().catch(() => null);
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return json({ error: "A valid JSON request body is required." }, 400);
  }

  const version = String(body.version ?? "").trim();
  const build = Number(body.build);
  const downloadURL = String(body.download_url ?? "").trim();
  const releaseNotes = String(body.release_notes ?? "").slice(0, 5000);

  // The version being published is the global minimum required version.
  // There is deliberately no per-license or per-device override.
  if (!/^\\d+\\.\\d+\\.\\d+$/.test(version) || version.length > 32) {
    return json({ error: "Invalid version. Use three numeric parts, for example 1.2.0." }, 400);
  }

  if (!Number.isSafeInteger(build) || build < 1 || build > 2147483647) {
    return json({ error: "Invalid build number. Enter a whole number from 1 to 2147483647." }, 400);
  }

  let parsedURL: URL;
  try {
    parsedURL = new URL(downloadURL);
  } catch {
    return json({ error: "IPA download URL is missing or invalid. Paste a direct HTTPS download link to the signed IPA." }, 400);
  }
  if (parsedURL.protocol !== "https:" || !parsedURL.hostname || parsedURL.username || parsedURL.password) {
    return json({ error: "IPA download URL must be a valid public HTTPS link." }, 400);
  }

  // Insert first so a failed insert never clears the currently published release.
  const { data, error } = await db
    .from("rein_app_releases")
    .insert({
      version,
      build,
      download_url: downloadURL,
      minimum_version: version,
      release_notes: releaseNotes,
      is_latest: true,
    })
    .select("id")
    .single();

  if (error) {
    if (error.code === "23505") {
      return json({ error: "This version and build have already been published. Increase the build number or version." }, 409);
    }
    return json({ error: "Could not save the release. Check the release table and try again." }, 500);
  }

  // Keep only the newest release flagged as latest. The public endpoint also
  // orders by published_at, so the newly inserted release remains discoverable
  // even if this cleanup query encounters a transient error.
  const { error: clearError } = await db
    .from("rein_app_releases")
    .update({ is_latest: false })
    .eq("is_latest", true)
    .neq("id", data.id);

  await audit(db, actorID, "release.published", data.id, { version, build });

  if (clearError) {
    return json({
      success: true,
      release_id: data.id,
      warning: "The release was published, but older latest flags could not be cleared.",
    });
  }

  return json({ success: true, release_id: data.id });
});
