import { GALLERY_HEADER, type Hello, readGalleryClaim, rejection } from "./admission";
import { checkClaim, ownerKey } from "./drop";
import { type GalleryMap, MAX_GALLERY_BYTES, readGalleryMap } from "./galleryMap";
import { detailPage, listPage, missingPage } from "./galleryPages";
import { mapSVG } from "./gallerySVG";
import type { Gallery } from "./galleryStore";
import { admit, clientIP, type Env } from "./index";
import { language } from "./language";

const ENTRY = /^\/(g|gallery)\/([0-9a-f]{32})(\.json|\/report|\/preview\.svg|\/\d{1,8}\.svg)?$/;
const MAX_FORM_BYTES = 8 * 1024;

export function galleryStore(env: Env): DurableObjectStub<Gallery> {
  return env.GALLERY.get(env.GALLERY.idFromName("gallery"));
}

export async function routeGallery(request: Request, env: Env, url: URL): Promise<Response> {
  const lang = language(request.headers.get("Accept-Language"));
  const [, root, id, part] = ENTRY.exec(url.pathname) ?? [];
  if (root === "g" && !part && (request.method === "PUT" || request.method === "DELETE" || request.headers.has(GALLERY_HEADER))) {
    return routeOwner(request, env, id);
  }
  if (id && part === "/report" && request.method === "POST") return report(request, env, id);
  if (request.method !== "GET" && request.method !== "HEAD") return new Response("method not allowed", { status: 405 });

  const apiIndex = url.pathname === "/g";
  if ((apiIndex && request.headers.get("Accept")?.includes("text/html")) || url.pathname === "/gallery/" || (root === "g" && !part)) {
    const location = id ? `/gallery/${id}` : "/gallery";
    return new Response(null, { status: 308, headers: { Location: location + url.search, "Cache-Control": "no-store" } });
  }
  if (apiIndex || url.pathname === "/g.json" || url.pathname === "/gallery") {
    const query = (url.searchParams.get("q") ?? "").trim().slice(0, 100);
    const entries = await galleryStore(env).list(query);
    if (url.pathname === "/gallery") return listPage(lang, entries, query);
    const response = json({ maps: entries });
    if (apiIndex) response.headers.set("Vary", "Accept");
    return response;
  }
  if (!id || (root === "gallery" && part === ".json")) return missingPage(lang);
  const live = await galleryStore(env).map(id);
  if (!live) return part === ".json" ? rejection(404, "unknown", "no such map") : missingPage(lang);
  if (part === ".json") return json(live);
  const map = JSON.parse(live) as GalleryMap;
  if (!part) return detailPage(lang, id, map, url.searchParams.has("reported"));
  return part === "/preview.svg" ? svg(map, null) : svg(map, part.slice(1, -4));
}

async function routeOwner(request: Request, env: Env, id: string): Promise<Response> {
  const claim = readGalleryClaim(request);
  if (!claim) return rejection(400, "proto", "claim required");
  const owner = ownerKey(claim.frame);
  const invalid = checkClaim(request, claim.frame) ?? (owner ? null : rejection(400, "proto", "bad owner key"));
  if (invalid || !owner) return invalid as Response;
  const refusal = await admit(request, env, `g/${id}`, claim.bytes);
  if (refusal) return refusal;
  if (request.method === "PUT") return submit(request, env, id, owner, claim);
  if (request.method === "DELETE") {
    return (await galleryStore(env).withdraw(id, owner)) ? new Response(null, { status: 204 }) : unknown();
  }
  const status = await galleryStore(env).status(id, owner);
  return status ? json(status, "no-store") : unknown();
}

async function submit(request: Request, env: Env, id: string, owner: Uint8Array, claim: Hello): Promise<Response> {
  const length = Number(request.headers.get("Content-Length") ?? NaN);
  if (!Number.isSafeInteger(length) || length <= 0) return rejection(411, "proto", "content length required");
  if (length > MAX_GALLERY_BYTES) return rejection(413, "size", "map too large");
  if (length !== claim.frame.n) return rejection(400, "proto", "size does not match the claim");
  if (await isLimited(request, env, "submit")) return rejection(429, "rate", "too many submissions");
  const map = readGalleryMap(await request.text());
  if (!map) return rejection(400, "map", "map could not be read");
  const result = await galleryStore(env).submit(id, owner, JSON.stringify(map));
  if (result === "owner") return rejection(409, "owner", "not the owner of this map");
  if (result === "full") return rejection(503, "full", "too many maps are waiting");
  return new Response(null, { status: 204 });
}

async function report(request: Request, env: Env, id: string): Promise<Response> {
  const form = await readForm(request);
  const reason = form?.get("reason")?.trim().slice(0, 500);
  if (!reason) return new Response("bad request", { status: 400 });
  if (await isLimited(request, env, "report")) return new Response("too many reports", { status: 429 });
  await galleryStore(env).report(id, reason);
  return redirect(`/gallery/${id}?reported`);
}

export async function readForm(request: Request): Promise<URLSearchParams | null> {
  const length = Number(request.headers.get("Content-Length") ?? NaN);
  if (!(length > 0 && length <= MAX_FORM_BYTES)) return null;
  return new URLSearchParams(await request.text());
}

async function isLimited(request: Request, env: Env, action: string): Promise<boolean> {
  return !(await env.GALLERY_LIMITER.limit({ key: `${action}:${clientIP(request)}` })).success;
}

export function svg(map: GalleryMap, page: string | null): Response {
  const target = page === null
    ? map.maps.reduce((best, item) => (item.spaces.length > best.spaces.length ? item : best))
    : map.maps.find((item) => String(item.id) === page);
  if (!target) return new Response("not found", { status: 404 });
  return new Response(mapSVG(target, page !== null), {
    headers: {
      "Content-Type": "image/svg+xml; charset=utf-8",
      "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'",
      "X-Content-Type-Options": "nosniff",
      "Cache-Control": "private, max-age=3600",
    },
  });
}

function json(body: string | object, caching = "public, max-age=60"): Response {
  return new Response(typeof body === "string" ? body : JSON.stringify(body), {
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": caching },
  });
}

export function redirect(location: string): Response {
  return new Response(null, { status: 303, headers: { Location: location, "Cache-Control": "no-store" } });
}

function unknown(): Response {
  return rejection(404, "unknown", "no such map");
}
