import { requireAdmin, json, preflight } from "../_shared/admin.ts";

Deno.serve(async (req) => {
  const options = preflight(req);
  if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = await requireAdmin(req);
  if (auth instanceof Response) return auth;
  const { db } = auth;
  const now = new Date().toISOString();

  const [active, expired, devices, latest, total, lifetime] = await Promise.all([
    db.from("rein_licenses").select("id", { count: "exact", head: true })
      .eq("status", "active").or(\`expires_at.is.null,expires_at.gt.\${now}\`),
    db.from("rein_licenses").select("id", { count: "exact", head: true })
      .or(\`status.eq.expired,and(status.eq.active,expires_at.lte.\${now})\`),
    db.from("rein_licenses").select("id", { count: "exact", head: true })
      .not("device_id_hash", "is", null),
    db.from("rein_app_releases").select("version").eq("is_latest", true)
      .order("published_at", { ascending: false }).limit(1).maybeSingle(),
    db.from("rein_licenses").select("id", { count: "exact", head: true }),
    db.from("rein_licenses").select("id", { count: "exact", head: true })
      .eq("status", "active").is("expires_at", null),
  ]);

  const failures = [active.error, expired.error, devices.error, latest.error, total.error, lifetime.error].filter(Boolean);
  if (failures.length > 0) {
    const details = failures.map((error) => ({ code: error!.code ?? null, message: error!.message }));
    console.error("admin-dashboard query failed", details);
    return json({ error: "Dashboard query failed", details }, 500);
  }

  return json({
    total_licenses: total.count ?? 0,
    active_licenses: active.count ?? 0,
    expired_licenses: expired.count ?? 0,
    lifetime_licenses: lifetime.count ?? 0,
    registered_devices: devices.count ?? 0,
    latest_version: latest.data?.version ?? "—",
  });
});
