import { requireAdmin, json, preflight, sha256, audit } from "../_shared/admin.ts";

Deno.serve(async (req) => {
  const options = preflight(req);
  if (options) return options;
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const auth = await requireAdmin(req);
  if (auth instanceof Response) return auth;
  const { db, actorID } = auth;
  const body = await req.json().catch(() => ({}));
  const label = String(body.label ?? "").trim().slice(0, 100);
  const requestedDuration = String(body.duration ?? "").trim();
  let expiresAt: string | null = null;
  let durationLabel = "";

  // Preserve compatibility with older Admin builds that send expires_in_days.
  if (!requestedDuration) {
    const rawDays = Number(body.expires_in_days);
    const days = Number.isFinite(rawDays) && rawDays > 0 ? Math.min(3650, Math.floor(rawDays)) : 30;
    expiresAt = new Date(Date.now() + days * 86400000).toISOString();
    durationLabel = days === 1 ? "1 Day" : String(days) + " Days";
  } else {
    switch (requestedDuration) {
      case "1_day":
        durationLabel = "1 Day";
        expiresAt = new Date(Date.now() + 86400000).toISOString();
        break;
      case "3_days":
        durationLabel = "3 Days";
        expiresAt = new Date(Date.now() + 3 * 86400000).toISOString();
        break;
      case "7_days":
        durationLabel = "7 Days";
        expiresAt = new Date(Date.now() + 7 * 86400000).toISOString();
        break;
      case "30_days":
        durationLabel = "30 Days";
        expiresAt = new Date(Date.now() + 30 * 86400000).toISOString();
        break;
      case "lifetime":
        durationLabel = "Lifetime";
        expiresAt = null;
        break;
      case "custom_hours": {
        const hours = Number(body.expires_in_hours);
        if (!Number.isInteger(hours) || hours < 1 || hours > 87600) {
          return json({ error: "Custom hours must be a whole number from 1 to 87600." }, 400);
        }
        durationLabel = String(hours) + " Hours";
        expiresAt = new Date(Date.now() + hours * 3600000).toISOString();
        break;
      }
      default:
        return json({ error: "Unsupported license duration." }, 400);
    }
  }

  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  const raw = Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
  const groups = raw.match(/.{1,6}/g) ?? [];
  const key = "REIN-" + groups.join("-");
  const hash = await sha256(key);
  const masked = "REIN-••••••-" + raw.slice(-6);

  const { data, error } = await db.from("rein_licenses").insert({
    label: label || "Unassigned",
    key_hash: hash,
    masked_key: masked,
    expires_at: expiresAt,
  }).select("id").single();

  if (error) {
    console.error("admin-create-license insert failed", {
      code: error.code, message: error.message, details: error.details, hint: error.hint,
    });
    return json({ error: "Could not create license", code: error.code ?? null, detail: error.message }, 500);
  }

  await audit(db, actorID, "license.created", data.id, {
    label, duration: durationLabel, expires_at: expiresAt,
  });
  return json({ license_key: key, expires_at: expiresAt, duration: durationLabel });
});
