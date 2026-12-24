import { rejection } from "./admission";
import { ascii, b64urlDecode, sha256, timingSafeEqual } from "./proto";

const KEYS_TTL_MS = 10 * 60 * 1000;
const KEYS_MIN_REFRESH_MS = 30 * 1000;
const SKEW_SECONDS = 60;
const DEV_COOKIE = "circles_dev";
const MIN_DEV_TOKEN_LENGTH = 32;
const LOCAL_HOSTS = new Set(["127.0.0.1", "localhost"]);

export interface AccessEnv {
  ACCESS_TEAM_DOMAIN?: string;
  ACCESS_AUD?: string;
  ADMIN_DEV_TOKEN?: string;
}

type SigningKey = JsonWebKey & { kid?: string };

let cache: { team: string; keys: SigningKey[]; at: number } | null = null;

async function signingKeys(team: string, isRefresh: boolean): Promise<SigningKey[]> {
  if (cache?.team === team && Date.now() - cache.at < (isRefresh ? KEYS_MIN_REFRESH_MS : KEYS_TTL_MS)) return cache.keys;
  const response = await fetch(`https://${team}/cdn-cgi/access/certs`);
  if (!response.ok) throw new Error("access keys unavailable");
  const { keys } = await response.json<{ keys: SigningKey[] }>();
  cache = { team, keys, at: Date.now() };
  return keys;
}

function segment(value: string | undefined): { [key: string]: unknown } | null {
  const bytes = b64urlDecode(value);
  if (!bytes) return null;
  try {
    const result = JSON.parse(new TextDecoder().decode(bytes));
    return result && typeof result === "object" ? result : null;
  } catch {
    return null;
  }
}

export async function verifyAccessToken(token: string, team: string, audience: string): Promise<boolean> {
  const parts = token.split(".");
  const [header, claims, signature] = [segment(parts[0]), segment(parts[1]), b64urlDecode(parts[2])];
  if (parts.length !== 3 || !header || !claims || !signature) return false;
  if (header.alg !== "RS256" || typeof header.kid !== "string") return false;
  const isMatch = (key: SigningKey) => key.kid === header.kid;
  const jwk = (await signingKeys(team, false)).find(isMatch) ?? (await signingKeys(team, true)).find(isMatch);
  if (!jwk) return false;
  const algorithm = { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" };
  const key = await crypto.subtle.importKey("jwk", jwk, algorithm, false, ["verify"]);
  if (!(await crypto.subtle.verify(algorithm.name, key, signature, ascii(`${parts[0]}.${parts[1]}`)))) return false;
  const now = Math.floor(Date.now() / 1000);
  const audiences = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
  return audiences.includes(audience)
    && claims.iss === `https://${team}`
    && typeof claims.exp === "number" && claims.exp >= now - SKEW_SECONDS
    && (typeof claims.nbf !== "number" || claims.nbf <= now + SKEW_SECONDS);
}

function devToken(request: Request, env: AccessEnv, url: URL): string | null {
  const token = env.ADMIN_DEV_TOKEN;
  if (!token || token.length < MIN_DEV_TOKEN_LENGTH || env.ACCESS_AUD) return null;
  const host = request.headers.get("Host")?.split(":")[0] ?? "";
  return LOCAL_HOSTS.has(url.hostname) && LOCAL_HOSTS.has(host) ? token : null;
}

async function matches(provided: string | null | undefined, expected: string): Promise<boolean> {
  return !!provided && timingSafeEqual(await sha256(ascii(provided)), await sha256(ascii(expected)));
}

/** Returns the response to send instead of the admin page, or null for a signed-in admin. */
export async function refuseAdmin(request: Request, env: AccessEnv, url: URL): Promise<Response | null> {
  const local = devToken(request, env, url);
  if (local) {
    if (await matches(url.searchParams.get("dev"), local)) {
      const headers = { Location: "/admin", "Set-Cookie": `${DEV_COOKIE}=${local}; Path=/admin; HttpOnly; SameSite=Strict` };
      return new Response(null, { status: 303, headers });
    }
    const cookie = new RegExp(`(?:^|; )${DEV_COOKIE}=([^;]+)`).exec(request.headers.get("Cookie") ?? "")?.[1];
    if (await matches(cookie, local)) return null;
  }
  if (!env.ACCESS_TEAM_DOMAIN || !env.ACCESS_AUD) return new Response("not found", { status: 404 });
  const token = request.headers.get("Cf-Access-Jwt-Assertion");
  const isAdmin = token && (await verifyAccessToken(token, env.ACCESS_TEAM_DOMAIN, env.ACCESS_AUD));
  return isAdmin ? null : rejection(401, "access", "admin sign-in required");
}
