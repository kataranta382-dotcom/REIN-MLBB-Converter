import { requireAdmin, json, preflight, audit } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { db, actorID } = auth;
  const body = await req.json().catch(() => ({}));
  const id = String(body.license_id ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(id)) return json({ error: "Invalid license id" }, 400);
  const { error } = await db.from("rein_licenses").update({
    device_id_hash: null,
    device_id: null,
    device_model: null,
    device_name: null,
    ios_version: null,
    app_version: null,
    device_activated_at: null,
    updated_at: new Date().toISOString()
  }).eq("id", id);
  if (error) return json({ error: "Could not reset device binding" }, 500);
  await audit(db, actorID, "license.device_reset", id);
  return json({ success: true });
});