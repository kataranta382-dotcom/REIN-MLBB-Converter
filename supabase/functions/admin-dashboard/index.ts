import { requireAdmin, json, preflight } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { db } = auth;
  const now = new Date().toISOString();
  const [active, expired, devices, latest] = await Promise.all([
    db.from("rein_licenses").select("id", { count: "exact", head: true }).eq("status", "active").gt("expires_at", now),
    db.from("rein_licenses").select("id", { count: "exact", head: true }).or(`status.eq.expired,and(status.eq.active,expires_at.lte.${now})`),
    db.from("rein_licenses").select("id", { count: "exact", head: true }).not("device_id_hash", "is", null),
    db.from("rein_app_releases").select("version").eq("is_latest", true).order("published_at", { ascending: false }).limit(1).maybeSingle(),
  ]);
  if (active.error || expired.error || devices.error || latest.error) { const errors = [active.error, expired.error, devices.error, latest.error].filter(Boolean).map((e) => ({ code: e!.code ?? null, message: e!.message })); console.error("admin-dashboard query failed", errors); return json({ error: "Dashboard query failed", details: errors }, 500); }
  return json({ active_licenses: active.count ?? 0, expired_licenses: expired.count ?? 0, registered_devices: devices.count ?? 0, latest_version: latest.data?.version ?? "—" });
});