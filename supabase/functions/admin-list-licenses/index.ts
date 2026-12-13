import { requireAdmin, json, preflight } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { data, error } = await auth.db.from("rein_licenses").select("id,label,masked_key,status,device_id,device_model,device_name,ios_version,app_version,device_activated_at,updated_at,expires_at,created_at").order("created_at", { ascending: false }).limit(200);
  if (error) { console.error("admin-list-licenses query failed", { code: error.code, message: error.message, details: error.details, hint: error.hint }); return json({ error: "Could not load licenses", code: error.code ?? null, detail: error.message }, 500); }
  return json(data ?? []);
});