import { requireAdmin, json, preflight, sha256, audit } from "../_shared/admin.ts";
Deno.serve(async (req) => {
  const options = preflight(req); if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = await requireAdmin(req); if (auth instanceof Response) return auth;
  const { db, actorID } = auth;
  const body = await req.json().catch(() => ({}));
  const label = String(body.label ?? "").trim().slice(0, 100);
  const days = Math.max(1, Math.min(3650, Number(body.expires_in_days) || 30));
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  const raw = Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
  const key = `REIN-${raw.match(/.{1,6}/g)!.join("-")}`;
  const hash = await sha256(key);
  const masked = `REIN-••••••-${raw.slice(-6)}`;
  const expiresAt = new Date(Date.now() + days * 86400000).toISOString();
  const { data, error } = await db.from("rein_licenses").insert({ label: label || "Unassigned", key_hash: hash, masked_key: masked, expires_at: expiresAt }).select("id").single();
  if (error) {
    // Return a concise Postgres diagnostic to the authenticated admin so schema/configuration
    // failures can be identified instead of masking every failure as the same HTTP 500.
    console.error("admin-create-license insert failed", { code: error.code, message: error.message, details: error.details, hint: error.hint });
    return json({ error: "Could not create license", code: error.code ?? null, detail: error.message }, 500);
  }
  await audit(db, actorID, "license.created", data.id, { label, expires_at: expiresAt });
  return json({ license_key: key });
});