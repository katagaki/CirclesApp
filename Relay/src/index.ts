import { AUTHENTICATED_HEADER, DROP_HEADER, readDrop, readEvidence, readHello, rejection } from "./admission";
import { Room, HELLO_SKEW_SECONDS, MAX_IMAGE_BYTES } from "./room";
import { Drop, checkDrop } from "./drop";
import type { AccessEnv } from "./access";
import { routeAdmin } from "./admin";
import { routeGallery } from "./gallery";
import { Gallery } from "./galleryStore";
import { appSiteAssociation, landing } from "./landing";
import { Identity } from "./identity";
import type { PushEnv } from "./push";
import { type AttestEnv, type Verified, attestMode, isLoopback, verifyAttestation } from "./attest";
import { DEVICE_ID, attestInput, b64urlDecode, b64urlEncode, sha256 } from "./proto";

export { Room, Identity, Drop, Gallery };

const ROOM_PATH = /^\/r\/([0-9a-f]{32})$/;
const IMAGE_PATH = /^\/r\/([0-9a-f]{32})\/i\/[0-9a-f]{32}$/;
const DROP_PATH = /^\/m\/([0-9a-f]{32})$/;
const HOMEPAGE = "https://ktgk.app/circles/";

export interface Env extends PushEnv, AttestEnv, AccessEnv {
  ROOM: DurableObjectNamespace<Room>;
  IDENTITY: DurableObjectNamespace<Identity>;
  DROP: DurableObjectNamespace<Drop>;
  ATTEST_LIMITER: RateLimit;
  DROP_LIMITER: RateLimit;
  GALLERY: DurableObjectNamespace<Gallery>;
  GALLERY_LIMITER: RateLimit;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/health") return new Response("ok");
    if (url.pathname === "/" && url.search === "") return Response.redirect(HOMEPAGE, 302);
    if (url.pathname === "/.well-known/apple-app-site-association") return appSiteAssociation(env);
    const image = IMAGE_PATH.exec(url.pathname);
    if (image) return routeImage(request, env, image[1]);
    const drop = DROP_PATH.exec(url.pathname);
    if (drop) return routeDrop(request, env, drop[1]);
    if (/^\/admin(\/|$)/.test(url.pathname)) return routeAdmin(request, env, url);
    if (url.pathname === "/g.json" || /^\/(g|gallery)(\/|$)/.test(url.pathname)) return routeGallery(request, env, url);
    const match = ROOM_PATH.exec(url.pathname);
    if (!match) return new Response("bad request", { status: 400 });
    if (request.method !== "GET" || request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("expected websocket", { status: 400 });
    }
    const hello = readHello(request);
    if (!hello) return rejection(401, "auth", "authenticated hello required");
    const frame = hello.frame;
    if (typeof frame.d !== "string" || !DEVICE_ID.test(frame.d)) return rejection(400, "proto", "bad device id");
    if (!Number.isSafeInteger(frame.ts) || (frame.ts as number) < 0) return rejection(400, "proto", "bad timestamp");
    if (Math.abs(Math.floor(Date.now() / 1000) - (frame.ts as number)) > HELLO_SKEW_SECONDS) return rejection(401, "auth", "stale hello");
    const refusal = await admit(request, env, match[1], hello.bytes);
    if (refusal) return refusal;
    const forwarded = new Request(request);
    forwarded.headers.set(AUTHENTICATED_HEADER, "1");
    return env.ROOM.get(env.ROOM.idFromName(match[1])).fetch(forwarded);
  },
};

export async function admit(request: Request, env: Env, scope: string, claim: Uint8Array): Promise<Response | null> {
  const mode = attestMode(env, isLoopback(new URL(request.url).hostname));
  const evidence = readEvidence(request);
  if (mode === "off" || (evidence === undefined && mode !== "required")) return null;
  if (!evidence) return rejection(403, "attest", "attestation required");
  const limit = await env.ATTEST_LIMITER.limit({ key: clientIP(request) });
  if (!limit.success) return rejection(429, "rate", "too many attestations");
  const result = await attest(env, evidence, await sha256(attestInput(scope, claim)));
  if (!result.ok) {
    console.warn(`relay: attestation refused: ${result.reason}`);
    return rejection(403, "attest", result.reason);
  }
  return null;
}

export function clientIP(request: Request): string {
  return request.headers.get("CF-Connecting-IP") ?? "unknown";
}

async function routeDrop(request: Request, env: Env, id: string): Promise<Response> {
  const isRead = request.method === "GET" || request.method === "HEAD";
  if (isRead && !request.headers.has(DROP_HEADER)) return landing(request, id);
  if (request.method !== "GET" && request.method !== "PUT" && request.method !== "DELETE") {
    return new Response("method not allowed", { status: 405 });
  }
  const claim = readDrop(request);
  if (!claim) return rejection(400, "proto", "claim required");
  const invalid = checkDrop(request, claim.frame);
  if (invalid) return invalid;
  const refusal = await admit(request, env, `m/${id}`, claim.bytes);
  if (refusal) return refusal;
  if (request.method === "PUT") {
    const limit = await env.DROP_LIMITER.limit({ key: clientIP(request) });
    if (!limit.success) return rejection(429, "rate", "too many uploads");
  }
  return env.DROP.get(env.DROP.idFromName(id)).fetch(request);
}

function routeImage(request: Request, env: Env, room: string): Promise<Response> | Response {
  if (request.method === "PUT") {
    const length = Number(request.headers.get("Content-Length") ?? NaN);
    if (!Number.isSafeInteger(length) || length <= 0) return rejection(411, "proto", "content length required");
    if (length > MAX_IMAGE_BYTES) return rejection(413, "proto", "image too large");
  } else if (request.method !== "GET") {
    return new Response("method not allowed", { status: 405 });
  }
  return env.ROOM.get(env.ROOM.idFromName(room)).fetch(request);
}

async function attest(env: Env, evidence: { [key: string]: unknown }, hash: Uint8Array): Promise<Verified> {
  if (evidence.t !== "appattest") return verifyAttestation(env, evidence, hash, null);
  const keyId = b64urlDecode(evidence.k);
  if (!keyId || keyId.length !== 32) return { ok: false, reason: "bad key id" };
  const identity = env.IDENTITY.get(env.IDENTITY.idFromName(b64urlEncode(keyId)));
  if (typeof evidence.o !== "string") return identity.authenticate(evidence, hash);
  const result = await verifyAttestation(env, evidence, hash, null);
  if (!result.ok) return result;
  return (await identity.enroll(result)) ? result : { ok: false, reason: "key already enrolled" };
}
