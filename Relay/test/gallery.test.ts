import { env } from "cloudflare:test";
import { beforeAll, describe, expect, it, vi } from "vitest";
import worker, { type Env } from "../src/index";
import { GALLERY_HEADER } from "../src/admission";
import { MAX_GALLERY_BYTES } from "../src/galleryMap";
import { ascii, b64urlEncode } from "../src/proto";
import { authKey, encodeJson, roomId } from "./client";
import androidListing from "./gallery-listing.json";

const HOST = "https://localhost";
const DEV_TOKEN = "d".repeat(40);
const limiter = { limit: async () => ({ success: true }) };
const local = { ...env, GALLERY_LIMITER: limiter, ADMIN_DEV_TOKEN: DEV_TOKEN } as unknown as Env;
const now = () => Math.floor(Date.now() / 1000);

function sample(name: string, changes: object = {}) {
  return {
    version: 1, id: crypto.randomUUID(), revision: 1, name, eventDate: "2099-04-27", source: "https://example.com/map",
    days: [{ id: 1, label: "Day 1", date: "2099-04-27" }],
    maps: [{
      id: 1, dayID: 1, name: "Hall A", image: "maps/1.webp", width: 1000, height: 800, spaceSize: 40,
      supportsSubspaces: false, fingerprint: "A".repeat(342),
      spaces: [
        { blockID: 1, block: "A", number: 1, x: 10, y: 10, layout: 1 },
        { blockID: 2, block: "B", number: 0, name: "Main <Stage>", x: 100, y: 10, width: 300, height: 200, layout: 1 },
      ],
    }],
    circles: [{ id: 1, name: "secret circle" }],
    notes: "secret note",
    ...changes,
  };
}

function call(path: string, init: RequestInit = {}, on: Env = local): Promise<Response> {
  const headers = new Headers(init.headers);
  if (typeof init.body === "string") headers.set("Content-Length", String(new TextEncoder().encode(init.body).length));
  return worker.fetch(new Request(HOST + path, { redirect: "manual", ...init, headers }), on);
}

function owner(method: string, id: string, key: Uint8Array, map?: object, on: Env = local): Promise<Response> {
  const body = map && JSON.stringify(map);
  const claim = {
    t: "gallery", op: { PUT: "put", GET: "get", DELETE: "del" }[method], ts: now(), o: b64urlEncode(key),
    ...(body ? { n: new TextEncoder().encode(body).length } : {}),
  };
  return call(`/g/${id}`, { method, body, headers: { [GALLERY_HEADER]: encodeJson(claim) } }, on);
}

const admin = { Host: "localhost", Cookie: `circles_dev=${DEV_TOKEN}`, Origin: HOST };
const act = (id: string, fields: Record<string, string>, headers: Record<string, string> = admin) =>
  call(`/admin/${id}`, { method: "POST", headers, body: new URLSearchParams(fields).toString() });

async function submitted(id: string): Promise<string> {
  const page = await (await call("/admin", { headers: admin })).text();
  return new RegExp(`action="/admin/${id}">\\s*<input type="hidden" name="submitted" value="(\\d+)"`).exec(page)?.[1] ?? "";
}

async function publish(name: string, changes: object = {}) {
  const [id, key] = [roomId(), authKey()];
  expect((await owner("PUT", id, key, sample(name, changes))).status).toBe(204);
  expect((await act(id, { action: "approve", submitted: await submitted(id) })).status).toBe(303);
  return { id, key };
}

describe("map gallery", () => {
  it("shows a map only after it is approved, without images, circles or notes", async () => {
    const [id, key] = [roomId(), authKey()];
    expect((await owner("PUT", id, key, sample("Approval Fes"))).status).toBe(204);
    expect(await (await owner("GET", id, key)).json()).toEqual({ status: "pending", isListed: false });
    expect((await call(`/gallery/${id}`)).status).toBe(404);
    expect((await call(`/g/${id}.json`)).status).toBe(404);
    expect((await call(`/gallery/${id}/1.svg`)).status).toBe(404);
    expect(await (await call("/gallery")).text()).not.toContain("Approval Fes");

    await act(id, { action: "approve", submitted: await submitted(id) });
    expect(await (await owner("GET", id, key)).json()).toEqual({ status: "approved", isListed: true });
    const json = await (await call(`/g/${id}.json`)).text();
    expect(json).toContain("Main <Stage>");
    expect(json).not.toMatch(/secret|webp/);
    const page = await (await call(`/gallery/${id}`)).text();
    expect(page).toContain(`circles-app://gallery?i=${id}`);
    expect(page).toContain("https://example.com/map");
    const listed = await (await call("/g.json?q=approval")).json<{ maps: object[] }>();
    expect(listed.maps).toMatchObject([{ id, name: "Approval Fes", eventDate: "2099-04-27", maps: 1, areas: 2 }]);
  });

  it("uses /gallery throughout the website and keeps the app API at /g", async () => {
    const { id, key } = await publish("Spring Fest");
    const list = await (await call("/gallery?q=spring")).text();
    expect(list).toContain('action="/gallery"');
    expect(list).toContain('href="/gallery"');
    expect(list).toContain(`href="/gallery/${id}"`);
    expect(list).toContain(`src="/gallery/${id}/preview.svg?`);
    const detail = await (await call(`/gallery/${id}`)).text();
    expect(detail).toContain('href="/gallery"');
    expect(detail).toContain(`action="/gallery/${id}/report"`);
    expect(detail).toContain(`href="/gallery/${id}/1.svg?`);
    expect((await call("/gallery.json")).ok).toBe(false);
    expect((await call(`/gallery/${id}.json`)).status).toBe(404);
    expect((await call(`/gallery/${id}`, { method: "DELETE" })).status).toBe(405);
    expect((await owner("GET", id, key)).status).toBe(200);
    expect((await call(`/g/${id}.json`)).headers.get("Content-Type")).toContain("application/json");
  });

  it("serves the JSON index directly at /g and keeps /g.json compatible", async () => {
    const { id } = await publish("Summer Fest");
    const index = await call("/g?q=summer");
    expect(index.headers.get("Content-Type")).toContain("application/json");
    expect(index.headers.get("Vary")).toBe("Accept");
    const listing = await index.json();
    expect(listing).toMatchObject({ maps: [{ id, name: "Summer Fest" }] });
    expect(await (await call("/g.json?q=summer")).json()).toEqual(listing);
    const all = await call("/g", { headers: { Accept: "application/json" } });
    expect(await all.json()).toEqual(await (await call("/g.json")).json());
  });

  it("redirects old bookmarks with their search and report state intact", async () => {
    const id = roomId();
    for (const [from, to] of [
      ["/g?q=a%26b", "/gallery?q=a%26b"],
      ["/gallery/", "/gallery"],
      [`/g/${id}?reported`, `/gallery/${id}?reported`],
    ]) {
      const response = await call(from, { headers: { Accept: "text/html,application/xhtml+xml,*/*;q=0.8" } });
      expect(response.status).toBe(308);
      expect(response.headers.get("Location")).toBe(to);
      expect(response.headers.get("Cache-Control")).toBe("no-store");
    }
  });

  it("leads with search and uses Safari's app banner for public pages only", async () => {
    const { id } = await publish("Gallery Fes");
    const list = await (await call("/gallery?q=Fes")).text();
    expect(list).toContain('<title>Map Gallery</title>');
    expect(list).toContain('<meta name="apple-itunes-app" content="app-id=6504527248">');
    expect(list).toContain('<main aria-label="Map Gallery"><form class="search"');
    expect(list).not.toMatch(/<header>|<h1>|apps\.apple\.com/);
    const detail = await (await call(`/gallery/${id}?reported`)).text();
    expect(detail).toContain(`<meta name="apple-itunes-app" content="app-id=6504527248, app-argument=https://circles.ktgk.app/gallery/${id}">`);
    expect(detail).toContain("<h1>Gallery Fes</h1>");
    expect(detail).not.toContain("apps.apple.com");
    const review = await (await call("/admin", { headers: admin })).text();
    expect(review).not.toContain("apple-itunes-app");
    expect(review).not.toContain("user-select: none");
  });

  it("keeps the approved version up while an update waits or is rejected", async () => {
    const { id, key } = await publish("Old Name");
    await owner("PUT", id, key, sample("New Name"));
    const stale = await submitted(id);
    expect(await (await call(`/gallery/${id}`)).text()).toContain("Old Name");
    await owner("PUT", id, key, sample("Newer Name"));
    expect((await act(id, { action: "approve", submitted: stale })).status).toBe(409);
    await act(id, { action: "reject", submitted: await submitted(id) });
    expect(await (await owner("GET", id, key)).json()).toEqual({ status: "rejected", isListed: true });
    expect(await (await call(`/gallery/${id}`)).text()).toContain("Old Name");
  });

  it("lets only the publisher update, check or withdraw a map", async () => {
    const { id, key } = await publish("Mine");
    expect((await owner("PUT", id, authKey(), sample("Theirs"))).status).toBe(409);
    expect((await owner("GET", id, authKey())).status).toBe(404);
    expect((await owner("DELETE", id, authKey())).status).toBe(404);
    expect((await owner("DELETE", id, key)).status).toBe(204);
    expect((await call(`/gallery/${id}`)).status).toBe(404);
  });

  it("accepts what the Android app publishes, with unnamed booths and named areas", async () => {
    const [id, key] = [roomId(), authKey()];
    expect((await owner("PUT", id, key, androidListing)).status).toBe(204);
    await act(id, { action: "approve", submitted: await submitted(id) });
    expect(await (await call(`/g/${id}.json`)).json()).toEqual(androidListing);
  });

  it("escapes published text", async () => {
    const { id } = await publish(`<script>"x"</script>`);
    for (const path of ["/gallery", `/gallery/${id}`]) {
      const page = await (await call(path)).text();
      expect(page).not.toContain("<script>");
      expect(page).toContain("&lt;script&gt;");
    }
    const svg = await call(`/gallery/${id}/1.svg`);
    expect(svg.headers.get("Content-Type")).toContain("image/svg+xml");
    expect(await svg.text()).toContain("Main &lt;Stage&gt;");
    expect((await call(`/gallery/${id}/preview.svg`)).status).toBe(200);
    expect((await call(`/gallery/${id}/9.svg`)).status).toBe(404);
  });

  it("refuses maps it cannot trust", async () => {
    const map = sample("Bad");
    const cases = [
      { source: "javascript:alert(1)" }, { eventDate: "2099-02-31" }, { name: "  " }, { maps: [] }, { version: 2 },
      { maps: [{ ...map.maps[0], spaces: [] }] }, { maps: [{ ...map.maps[0], fingerprint: "x" }] },
      { maps: [map.maps[0], map.maps[0]] }, { maps: [{ ...map.maps[0], width: 1e9 }] },
    ];
    for (const changes of cases) expect((await owner("PUT", roomId(), authKey(), sample("Bad", changes))).status).toBe(400);
    expect((await owner("PUT", roomId(), authKey(), sample("Big", { notes: "x".repeat(MAX_GALLERY_BYTES) }))).status).toBe(413);
    expect((await call(`/g/${roomId()}`, { method: "PUT", body: "{}" })).status).toBe(400);
    const required = { ...local, ATTEST_MODE: "required", ATTEST_DEV_OVERRIDE: undefined } as unknown as Env;
    expect((await owner("PUT", roomId(), authKey(), map, required)).status).toBe(403);
  });

  it("collects reports for the admin and lets them remove the map", async () => {
    const { id } = await publish("Reported");
    const report = await call(`/gallery/${id}/report`, { method: "POST", body: new URLSearchParams({ reason: "Wrong <b>event</b>" }).toString() });
    expect(report.status).toBe(303);
    expect(report.headers.get("Location")).toBe(`/gallery/${id}?reported`);
    const review = await (await call("/admin", { headers: admin })).text();
    expect(review).toContain("Wrong &lt;b&gt;event&lt;/b&gt;");
    expect(review).toContain(`href="/gallery/${id}"`);
    await act(id, { action: "dismiss" });
    expect(await (await call("/admin", { headers: admin })).text()).not.toContain("Wrong");
    await act(id, { action: "remove" });
    expect((await call(`/gallery/${id}`)).status).toBe(404);
  });

  it("speaks the reader's language", async () => {
    const page = (language: string) => call("/gallery", { headers: { "Accept-Language": language } }).then((response) => response.text());
    expect(await page("ja-JP")).toContain("マップギャラリー");
    expect(await page("fr")).toContain("Map Gallery");
  });
});

describe("admin access", () => {
  const TEAM = "circles-test.cloudflareaccess.com";
  const guarded = { ...local, ACCESS_TEAM_DOMAIN: TEAM, ACCESS_AUD: "aud-tag" } as unknown as Env;
  const algorithm = { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" };
  let keys: CryptoKeyPair;
  let others: CryptoKeyPair;

  async function token(changes: object = {}, signer = keys): Promise<string> {
    const part = (value: object) => b64urlEncode(ascii(JSON.stringify(value)));
    const claims = { aud: ["aud-tag"], iss: `https://${TEAM}`, exp: now() + 600, ...changes };
    const input = `${part({ alg: "RS256", kid: "key-1" })}.${part(claims)}`;
    return `${input}.${b64urlEncode(new Uint8Array(await crypto.subtle.sign(algorithm.name, signer.privateKey, ascii(input))))}`;
  }

  const visit = (jwt: string | null, on = guarded) =>
    call("/admin", { headers: jwt ? { "Cf-Access-Jwt-Assertion": jwt } : {} }, on).then((response) => response.status);

  beforeAll(async () => {
    keys = (await crypto.subtle.generateKey(algorithm, true, ["sign", "verify"])) as CryptoKeyPair;
    others = (await crypto.subtle.generateKey(algorithm, true, ["sign", "verify"])) as CryptoKeyPair;
    const jwk = { ...((await crypto.subtle.exportKey("jwk", keys.publicKey)) as JsonWebKey), kid: "key-1" };
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({ keys: [jwk] })));
    return () => vi.unstubAllGlobals();
  });

  it("accepts only tokens Cloudflare Access signed for this app", async () => {
    expect(await visit(await token())).toBe(200);
    expect(await visit(null)).toBe(401);
    expect(await visit("a.b.c")).toBe(401);
    expect(await visit(await token({ aud: ["other"] }))).toBe(401);
    expect(await visit(await token({ iss: "https://evil.cloudflareaccess.com" }))).toBe(401);
    expect(await visit(await token({ exp: now() - 3600 }))).toBe(401);
    expect(await visit(await token({}, others))).toBe(401);
  });

  it("is off until Access is set up, and the dev token works only on this machine", async () => {
    expect((await call("/admin", { headers: { Host: "localhost" } })).status).toBe(404);
    expect((await call("/admin", { headers: { ...admin, Host: "evil.example" } })).status).toBe(404);
    expect((await call("/admin", { headers: admin }, guarded)).status).toBe(401);
    expect((await call(`/admin?dev=${DEV_TOKEN}`, { headers: { Host: "localhost" } })).status).toBe(303);
  });

  it("refuses approvals sent from another site", async () => {
    expect((await act(roomId(), { action: "remove" }, { ...admin, Origin: "https://evil.example" })).status).toBe(403);
  });
});
