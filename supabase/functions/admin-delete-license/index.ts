import { requireAdmin, json, preflight, audit } from "../_shared/admin.ts";

Deno.serve(async (req) => {
  const options = preflight(req);
  if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = await requireAdmin(req);
  if (auth instanceof Response) return auth;

  const body = await req.json().catch(() => ({}));
  const id = String(body.license_id ?? "");
  if (!/^[0-9a-f-]{36}$/i.test(id)) return json({ error: "Invalid license id" }, 400);

  const { data, error } = await auth.db
    .from("rein_licenses")
    .delete()
    .eq("id", id)
    .select("id")
    .maybeSingle();

  if (error) {
    console.error("admin-delete-license failed", { code: error.code, message: error.message });
    return json({ error: "Could not delete license" }, 500);
  }
  if (!data) return json({ error: "License not found" }, 404);

  await audit(auth.db, auth.actorID, "license.deleted", id);
  return json({ success: true });
});
