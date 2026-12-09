import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ valid: false, status: "method_not_allowed", message: "Method not allowed." }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json({ valid: false, status: "server_error", message: "License service is not configured." }, 500);

  const body = await req.json().catch(() => ({}));
  const licenseKey = String(body.license_key ?? "").trim().toUpperCase();
  const deviceID = String(body.device_id ?? "").trim().toLowerCase();
  const deviceModel = String(body.device_model ?? "").trim().slice(0, 120);
  const deviceName = String(body.device_name ?? "").trim().slice(0, 160);
  const iosVersion = String(body.ios_version ?? "").trim().slice(0, 40);
  const appVersion = String(body.app_version ?? "").trim().slice(0, 80);

  if (!/^REIN(?:-[A-Z0-9]{6}){4}$/.test(licenseKey) || !/^[0-9a-f-]{36}$/.test(deviceID)) {
    return json({ valid: false, status: "invalid", message: "Invalid license key or device identifier." }, 400);
  }

  const keyHash = await sha256(licenseKey);
  const deviceHash = await sha256(deviceID);
  const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: license, error } = await db.from("rein_licenses")
    .select("id,status,expires_at,device_id_hash")
    .eq("key_hash", keyHash)
    .maybeSingle();

  if (error) return json({ valid: false, status: "server_error", message: "Could not validate license. Please try again." }, 500);
  if (!license) return json({ valid: false, status: "invalid", message: "License key not found." }, 403);
  if (license.status !== "active") {
    return json({ valid: false, status: license.status, message: "License is not active." }, 403);
  }

  if (license.expires_at && new Date(license.expires_at).getTime() <= Date.now()) {
    await db.from("rein_licenses").update({ status: "expired", updated_at: new Date().toISOString() }).eq("id", license.id);
    return json({ valid: false, status: "expired", message: "License has expired." }, 403);
  }

  if (license.device_id_hash && license.device_id_hash !== deviceHash) {
    return json({ valid: false, status: "device_mismatch", message: "This license is already bound to another device. Contact REIN Admin for a device reset." }, 403);
  }

  if (!license.device_id_hash) {
    // Atomic compare-and-set: only the first device can claim an unbound license.
    const { data: claimed, error: claimError } = await db.from("rein_licenses")
      .update({
        device_id_hash: deviceHash,
        device_id: deviceID,
        device_model: deviceModel || null,
        device_name: deviceName || null,
        ios_version: iosVersion || null,
        app_version: appVersion || null,
        device_activated_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      })
      .eq("id", license.id)
      .is("device_id_hash", null)
      .select("id")
      .maybeSingle();

    if (claimError) return json({ valid: false, status: "server_error", message: "Could not bind this device. Please try again." }, 500);
    if (!claimed) {
      // Another activation may have won the race; allow only if it was this same device.
      const { data: latest, error: latestError } = await db.from("rein_licenses")
        .select("device_id_hash,status,expires_at")
        .eq("id", license.id)
        .maybeSingle();
      if (latestError || !latest || latest.status !== "active" || latest.device_id_hash !== deviceHash) {
        return json({ valid: false, status: "device_mismatch", message: "This license is already bound to another device. Contact REIN Admin for a device reset." }, 403);
      }
    }
  }

  // Refresh metadata on every successful validation from the already-bound device.
  const now = new Date().toISOString();
  const { error: metadataError } = await db.from("rein_licenses").update({
    device_id: deviceID,
    device_model: deviceModel || null,
    device_name: deviceName || null,
    ios_version: iosVersion || null,
    app_version: appVersion || null,
    updated_at: now
  }).eq("id", license.id).eq("device_id_hash", deviceHash);
  if (metadataError) {
    return json({ valid: false, status: "server_error", message: "Could not update device information. Please try again." }, 500);
  }

  return json({
    valid: true,
    status: "active",
    message: "License verified. This device is authorized.",
    expires_at: license.expires_at ?? null,
  });
});
