import { requireAdmin, json, preflight, audit } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { db, actorID } = auth;
  const body = await req.json().catch(() => ({}));
  const id = String(body.license_id ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(id)) return json({ error: "Invalid license id" }, 400);
  const { error } = await db.from("rein_licenses").update({ status: "revoked", updated_at: new Date().toISOString() }).eq("id", id);
  if (error) return json({ error: "Could not revoke license" }, 500);
  await audit(db, actorID, "license.revoked", id);
  return json({ success: true });
});