import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  strToU8,
  unzipSync,
  zipSync,
  unzlibSync,
  zlibSync,
} from "https://esm.sh/fflate@0.8.2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-rein-license-key, x-rein-device-id",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Vary": "Origin",
};

const BUCKET = "rein-private-catalog";
const OBJECT = "catalog-source.zip";
const encoder = new TextEncoder();
const decoder = new TextDecoder();

type SourceState = {
  protectedFiles: Record<string, Uint8Array>;
  assetByID: Map<string, string>;
  protectedZip: Uint8Array;
  expiresAt: number;
};

let cachedState: SourceState | null = null;
let pendingState: Promise<SourceState> | null = null;

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", encoder.encode(value));
  return Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

function trustedArchiveHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/\\.$/, "");
  return host === "github.com"
    || host === "raw.githubusercontent.com"
    || host === "codeload.github.com"
    || host === "release-assets.githubusercontent.com"
    || host === "objects.githubusercontent.com"
    || host.endsWith(".githubusercontent.com")
    || host.endsWith(".supabase.co");
}

function isArchiveCandidate(raw: string): boolean {
  try {
    const value = new URL(raw.trim());
    const ext = value.pathname.split(".").pop()?.toLowerCase() ?? "";
    return ext === "zip" || ext === "unity3d";
  } catch {
    return false;
  }
}

function archiveURL(raw: string): string | null {
  try {
    const value = new URL(raw.trim());
    if (value.protocol !== "https:" || value.username || value.password) return null;
    const host = value.hostname.toLowerCase();
    if (!trustedArchiveHost(host)) return null;

    // Convert GitHub's HTML blob page to the equivalent raw file URL.
    if (host === "github.com") {
      const parts = value.pathname.split("/").filter(Boolean);
      if (parts.length >= 5 && parts[2] === "blob") {
        value.hostname = "raw.githubusercontent.com";
        value.pathname = "/" + [parts[0], parts[1], ...parts.slice(3)].join("/");
      }
    }
    const ext = value.pathname.split(".").pop()?.toLowerCase() ?? "";
    if (ext !== "zip" && ext !== "unity3d") return null;
    return value.href;
  } catch {
    return null;
  }
}

async function fetchTrustedArchive(rawURL: string): Promise<Response> {
  let current = new URL(rawURL);
  for (let hop = 0; hop <= 5; hop++) {
    if (current.protocol !== "https:" || !trustedArchiveHost(current.hostname)) {
      throw new Error("Archive URL or redirect host is not allowlisted.");
    }
    const response = await fetch(current, {
      headers: {
        "User-Agent": "REIN-MLBB-Converter/ProtectedCatalog",
        "Accept": "application/zip, application/octet-stream, */*",
      },
      redirect: "manual",
    });
    if (![301, 302, 303, 307, 308].includes(response.status)) return response;
    const location = response.headers.get("location");
    if (!location || hop === 5) throw new Error("Archive redirect limit exceeded.");
    current = new URL(location, current);
  }
  throw new Error("Archive redirect limit exceeded.");
}

async function assetID(url: string, secret: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("HMAC", key, encoder.encode(url));
  return Array.from(new Uint8Array(signature)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

function walkStrings(value: unknown, visit: (candidate: string) => void): void {
  if (typeof value === "string") {
    visit(value);
    return;
  }
  if (Array.isArray(value)) {
    for (const item of value) walkStrings(item, visit);
    return;
  }
  if (value && typeof value === "object") {
    for (const item of Object.values(value as Record<string, unknown>)) walkStrings(item, visit);
  }
}

function replaceStrings(value: unknown, replacement: (candidate: string) => string): unknown {
  if (typeof value === "string") return replacement(value);
  if (Array.isArray(value)) return value.map((item) => replaceStrings(item, replacement));
  if (value && typeof value === "object") {
    const result: Record<string, unknown> = {};
    for (const [key, item] of Object.entries(value as Record<string, unknown>)) {
      result[key] = replaceStrings(item, replacement);
    }
    return result;
  }
  return value;
}

function decodeCatalogJSON(data: Uint8Array, fileName: string): unknown {
  try {
    return JSON.parse(decoder.decode(data));
  } catch {
    throw new Error(`Invalid JSON resource in private catalog: ${fileName}`);
  }
}

async function verifyLicense(req: Request, serviceURL: string, serviceKey: string) {
  const licenseKey = (req.headers.get("x-rein-license-key") ?? "").trim().toUpperCase();
  const deviceID = (req.headers.get("x-rein-device-id") ?? "").trim().toLowerCase();

  if (!/^REIN(?:-[A-Z0-9]{6}){4}$/.test(licenseKey) || !/^[0-9a-f-]{36}$/.test(deviceID)) {
    return { ok: false as const, response: json({ error: "license_required", message: "Activate REIN on this device first." }, 401) };
  }

  const keyHash = await sha256(licenseKey);
  const deviceHash = await sha256(deviceID);
  const db = createClient(serviceURL, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: license, error } = await db.from("rein_licenses")
    .select("status,expires_at,device_id_hash")
    .eq("key_hash", keyHash)
    .maybeSingle();

  if (error) return { ok: false as const, response: json({ error: "license_service_error" }, 500) };
  if (!license || license.status !== "active") {
    return { ok: false as const, response: json({ error: "license_inactive" }, 403) };
  }
  if (license.expires_at && new Date(license.expires_at).getTime() <= Date.now()) {
    return { ok: false as const, response: json({ error: "license_expired" }, 403) };
  }
  // The existing validate-license function performs first-device binding.
  // Catalog access is only granted after that binding has been established.
  if (!license.device_id_hash || license.device_id_hash !== deviceHash) {
    return { ok: false as const, response: json({ error: "device_not_authorized" }, 403) };
  }
  return { ok: true as const };
}

async function loadSourceState(
  serviceURL: string,
  serviceKey: string,
  secret: string,
): Promise<SourceState> {
  const admin = createClient(serviceURL, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await admin.storage.from(BUCKET).download(OBJECT);
  if (error || !data) throw new Error("Private catalog is not uploaded to Supabase Storage.");
  const sourceBytes = new Uint8Array(await data.arrayBuffer());
  const sourceFiles = unzipSync(sourceBytes);
  const assetByID = new Map<string, string>();
  const urlBySource = new Map<string, string>();

  const registerURL = async (raw: string) => {
    const canonical = archiveURL(raw);
    if (!canonical || urlBySource.has(canonical)) return;
    const id = await assetID(canonical, secret);
    urlBySource.set(canonical, id);
    assetByID.set(id, canonical);
  };

  const binParts = Object.keys(sourceFiles)
    .filter((name) => /rein_skins_3_catalog_part_\d+\.bin$/i.test(name))
    .sort();

  // The ten NutCracker catalog chunks form one zlib-compressed JSON document.
  // Register its embedded archive links too, so decompression does not expose them.
  let decodedBinCatalog: unknown | null = null;
  if (binParts.length) {
    try {
      const combined = concatBytes(binParts.map((name) => sourceFiles[name]));
      decodedBinCatalog = JSON.parse(decoder.decode(unzlibSync(combined)));
      const candidates: string[] = [];
      walkStrings(decodedBinCatalog, (raw) => {
        if (!isArchiveCandidate(raw)) return;
        if (!archiveURL(raw)) {
          throw new Error("NutCracker catalog contains an archive URL with an unsupported host or non-HTTPS scheme.");
        }
        candidates.push(raw);
      });
      for (const raw of candidates) await registerURL(raw);
    } catch {
      throw new Error("The NutCracker compressed catalog could not be decoded; refusing to publish unprotected archive URLs.");
    }
  }

  // Register every archive reference in JSON resources. Await each HMAC operation.
  const allJSONURLs: string[] = [];
  for (const [name, bytes] of Object.entries(sourceFiles)) {
    if (!name.toLowerCase().endsWith(".json")) continue;
    walkStrings(decodeCatalogJSON(bytes, name), (raw) => {
      if (!isArchiveCandidate(raw)) return;
      if (!archiveURL(raw)) {
        throw new Error(`Catalog resource ${name} contains an archive URL with an unsupported host or non-HTTPS scheme.`);
      }
      allJSONURLs.push(raw);
    });
  }
  for (const raw of allJSONURLs) await registerURL(raw);

  const protectedFiles: Record<string, Uint8Array> = {};
  for (const [name, bytes] of Object.entries(sourceFiles)) {
    if (!name.toLowerCase().endsWith(".json")) {
      protectedFiles[name] = bytes;
      continue;
    }
    const root = decodeCatalogJSON(bytes, name);
    const replaced = replaceStrings(root, (raw) => {
      if (!isArchiveCandidate(raw)) return raw;
      const canonical = archiveURL(raw);
      if (!canonical) throw new Error(`Refusing to expose an unprotected archive URL in ${name}`);
      const id = urlBySource.get(canonical);
      if (!id) throw new Error(`Missing protected download identifier for ${name}`);
      const ext = canonical.toLowerCase().endsWith(".unity3d") ? "unity3d" : "zip";
      return `${serviceURL}/functions/v1/rein-catalog/download/${id}/asset.${ext}`;
    });
    protectedFiles[name] = strToU8(JSON.stringify(replaced));
  }

  if (decodedBinCatalog !== null) {
    const replaced = replaceStrings(decodedBinCatalog, (raw) => {
      if (!isArchiveCandidate(raw)) return raw;
      const canonical = archiveURL(raw);
      if (!canonical) throw new Error("Refusing to expose an unprotected archive URL in the compressed NutCracker catalog.");
      const id = urlBySource.get(canonical);
      if (!id) throw new Error("Missing protected download identifier in compressed NutCracker catalog.");
      const ext = canonical.toLowerCase().endsWith(".unity3d") ? "unity3d" : "zip";
      return `${serviceURL}/functions/v1/rein-catalog/download/${id}/asset.${ext}`;
    });
    const packed = zlibSync(strToU8(JSON.stringify(replaced)));
    const partSize = Math.ceil(packed.length / binParts.length);
    binParts.forEach((name, index) => {
      protectedFiles[name] = packed.slice(index * partSize, Math.min((index + 1) * partSize, packed.length));
    });

    // The iOS NutCracker reader consumes this decoded JSON resource from the
    // protected in-memory catalog. Keep the source chunks compressed in storage,
    // but expose only the URL-rewritten JSON inside the authenticated response.
    protectedFiles["Catalog/rein_nutcracker_catalog.json"] =
      strToU8(JSON.stringify(replaced));
  }

  const protectedZip = zipSync(protectedFiles, { level: 6 });
  return {
    protectedFiles,
    assetByID,
    protectedZip,
    expiresAt: Date.now() + 60_000,
  };
}

function concatBytes(parts: Uint8Array[]): Uint8Array {
  const total = parts.reduce((sum, part) => sum + part.length, 0);
  const result = new Uint8Array(total);
  let offset = 0;
  for (const part of parts) {
    result.set(part, offset);
    offset += part.length;
  }
  return result;
}

async function getSourceState(serviceURL: string, serviceKey: string, secret: string) {
  if (cachedState && cachedState.expiresAt > Date.now()) return cachedState;
  if (pendingState) return await pendingState;
  pendingState = loadSourceState(serviceURL, serviceKey, secret);
  try {
    cachedState = await pendingState;
    return cachedState;
  } finally {
    pendingState = null;
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "GET" && req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  const serviceURL = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const secret = Deno.env.get("REIN_CATALOG_LINK_SECRET");
  if (!serviceURL || !serviceKey || !secret || secret.length < 32) {
    return json({ error: "server_not_configured" }, 500);
  }

  const authorization = await verifyLicense(req, serviceURL, serviceKey);
  if (!authorization.ok) return authorization.response;

  let state: SourceState;
  try {
    state = await getSourceState(serviceURL, serviceKey, secret);
  } catch (error) {
    return json({ error: "catalog_unavailable", message: error instanceof Error ? error.message : "Catalog unavailable." }, 503);
  }

  const requestURL = new URL(req.url);
  const downloadMatch = requestURL.pathname.match(/\/download\/([0-9a-f]{64})\/(?:asset\.(?:zip|unity3d))$/i);
  if (req.method === "GET" && downloadMatch) {
    const sourceURL = state.assetByID.get(downloadMatch[1].toLowerCase());
    if (!sourceURL) return json({ error: "asset_not_found" }, 404);

    try {
      const upstream = await fetchTrustedArchive(sourceURL);
      if (!upstream.ok || !upstream.body) {
        return json({ error: "upstream_download_failed", status: upstream.status }, 502);
      }
      const length = Number(upstream.headers.get("content-length") ?? 0);
      if (length > 1024 * 1024 * 1024) return json({ error: "asset_too_large" }, 413);

      const headers = new Headers({
        ...corsHeaders,
        "Content-Type": "application/octet-stream",
        "Content-Disposition": `attachment; filename="REIN-asset.${requestURL.pathname.toLowerCase().endsWith(".unity3d") ? "unity3d" : "zip"}"`,
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
      });
      if (length > 0) headers.set("Content-Length", String(length));
      return new Response(upstream.body, { status: 200, headers });
    } catch {
      return json({ error: "upstream_download_failed" }, 502);
    }
  }

  const resourceMatch = requestURL.pathname.match(/\/resource\/([A-Za-z0-9._-]+)$/);
  if (req.method === "GET" && resourceMatch) {
    const resourceName = resourceMatch[1];
    if (resourceName === "." || resourceName === ".." || resourceName.includes("..")) {
      return json({ error: "invalid_resource" }, 400);
    }
    const resource = state.protectedFiles[`Catalog/${resourceName}`]
      ?? state.protectedFiles[resourceName];
    if (!resource) return json({ error: "resource_not_found" }, 404);
    return new Response(resource, {
      status: 200,
      headers: {
        ...corsHeaders,
        "Content-Type": resourceName.toLowerCase().endsWith(".json") ? "application/json" : "application/octet-stream",
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
      },
    });
  }

  if (req.method === "POST") {
    const body = await req.json().catch(() => ({}));
    if (body.action === "catalog") {
      return new Response(state.protectedZip, {
        status: 200,
        headers: {
          ...corsHeaders,
          "Content-Type": "application/zip",
          "Content-Disposition": "attachment; filename=\"rein-catalog.zip\"",
          "Cache-Control": "private, no-store",
          "X-Content-Type-Options": "nosniff",
        },
      });
    }
  }

  return json({ error: "invalid_request" }, 400);
});
