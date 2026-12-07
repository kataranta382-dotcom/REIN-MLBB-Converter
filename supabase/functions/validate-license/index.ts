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

  if (!/^REIN(?:-[A-Z0-9]{6}){4}$/.test(licenseKey) || !/^[0-9a-f-]{36}$/.test(deviceID)) {
    return json({ valid: false, status: "invalid", message: "Invalid license key or device identifier." }, 400);
  }

  const keyHash = await sha256(licenseKey);
  const deviceHash = await sha256(deviceID);
  const db = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await db.rpc("redeem_rein_license", {
    p_key_hash: keyHash,
    p_device_hash: deviceHash,
  });

  if (error || !data) {
    return json({ valid: false, status: "server_error", message: "Could not validate license. Please try again." }, 500);
  }

  const result = data as { valid?: boolean; status?: string; message?: string; expires_at?: string | null };
  return json({
    valid: result.valid === true,
    status: result.status ?? "invalid",
    message: result.message ?? "License validation failed.",
    expires_at: result.expires_at ?? null,
  }, result.valid === true ? 200 : 403);
});
