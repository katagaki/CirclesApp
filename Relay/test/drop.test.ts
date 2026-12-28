import { env, runDurableObjectAlarm, runInDurableObject } from "cloudflare:test";
import { describe, expect, it, vi } from "vitest";
import worker, { type Env } from "../src/index";
import { ATTEST_HEADER, DROP_HEADER } from "../src/admission";
import { Drop, MAX_DROP_BYTES, MAX_DROP_TTL_SECONDS } from "../src/drop";
import { attestInput, b64urlEncode, sha256 } from "../src/proto";
import { appIdHash, assertion, assertionKeys } from "./attest";
import { authKey, encodeJson, roomId } from "./client";
import link from "./map-link.json";

const now = () => Math.floor(Date.now() / 1000);
const DAY = 24 * 60 * 60;
const local = { ...env, DROP_LIMITER: { limit: async () => ({ success: true }) } } as unknown as Env;

interface Options {
  owner?: Uint8Array;
  body?: Uint8Array;
  claim?: { [key: string]: unknown };
  evidence?: unknown;
  host?: string;
  length?: number;
  env?: Env;
}

function send(method: string, id: string, options: Options = {}): Promise<Response> {
  const { owner, body } = options;
  const claim = {
    t: "drop", op: { PUT: "put", GET: "get", DELETE: "del" }[method], ts: now(),
    ...(owner ? { o: b64urlEncode(owner) } : {}),
    ...(body ? { n: body.length, e: now() + DAY } : {}),
    ...options.claim,
  };
  const headers = new Headers({ [DROP_HEADER]: encodeJson(claim) });
  if (body) headers.set("Content-Length", String(options.length ?? body.length));
  if (options.evidence !== undefined) headers.set(ATTEST_HEADER, encodeJson(options.evidence));
  const host = options.host ?? "http://localhost";
  return worker.fetch(new Request(`${host}/m/${id}`, { method, headers, body: body as BodyInit }), options.env ?? local);
}

const bytes = (text: string) => new TextEncoder().encode(text);
const stored = async (id: string) => (await env.IMAGES.list({ prefix: `m/${id}/` })).objects.length;
const stub = (id: string) => env.DROP.get(env.DROP.idFromName(id));

describe("map drops", () => {
  it("stores, serves, replaces and deletes a map", async () => {
    const id = roomId();
    const owner = authKey();
    expect((await send("GET", id)).status).toBe(404);
    expect((await send("PUT", id, { owner, body: bytes("first") })).status).toBe(204);
    expect(await (await send("GET", id)).text()).toBe("first");
    expect((await send("PUT", id, { owner, body: bytes("second one") })).status).toBe(204);
    expect(await (await send("GET", id)).text()).toBe("second one");
    expect((await send("DELETE", id, { owner })).status).toBe(204);
    expect((await send("GET", id)).status).toBe(404);
    expect(await stored(id)).toBe(0);
    expect((await send("DELETE", id, { owner })).status).toBe(404);
  });

  it("lets only the owner replace or delete a map", async () => {
    const id = roomId();
    expect((await send("PUT", id, { owner: authKey(), body: bytes("mine") })).status).toBe(204);
    expect((await send("PUT", id, { owner: authKey(), body: bytes("theirs") })).status).toBe(409);
    expect((await send("DELETE", id, { owner: authKey() })).status).toBe(409);
    expect((await send("DELETE", id)).status).toBe(400);
    expect(await (await send("GET", id)).text()).toBe("mine");
  });

  it("deletes a map when it expires, and stops serving it even before the alarm runs", async () => {
    const id = roomId();
    const owner = authKey();
    await (await send("PUT", id, { owner, body: bytes("map") })).arrayBuffer();
    expect(await runDurableObjectAlarm(stub(id))).toBe(true);
    expect(await (await send("GET", id)).text()).toBe("map");
    await runInDurableObject(stub(id), async (_instance, state) => {
      const record = await state.storage.get<{ expires: number }>("drop");
      await state.storage.put("drop", { ...record, expires: Date.now() - 1 });
    });
    expect((await send("GET", id)).status).toBe(404);
    expect(await stored(id)).toBe(1);
    expect(await runDurableObjectAlarm(stub(id))).toBe(true);
    expect(await stored(id)).toBe(0);
    await runInDurableObject(stub(id), async (_instance, state) => {
      expect((await state.storage.list()).size).toBe(0);
      expect(await state.storage.getAlarm()).toBeNull();
    });
  });

  it("refuses bad sizes, expiries and claims before touching storage", async () => {
    const owner = authKey();
    const body = bytes("map");
    const untouched = { ...local, DROP: { idFromName: vi.fn(), get: vi.fn(() => { throw new Error("touched"); }) } } as unknown as Env;
    const put = (options: Options) => send("PUT", roomId(), { owner, body, env: untouched, ...options }).then((r) => r.status);
    expect(await put({ length: MAX_DROP_BYTES + 1 })).toBe(413);
    expect(await put({ claim: { n: 4 } })).toBe(400);
    expect(await put({ claim: { e: now() - 1 } })).toBe(400);
    expect(await put({ claim: { e: now() + MAX_DROP_TTL_SECONDS + 60 } })).toBe(400);
    expect(await put({ claim: { e: "soon" } })).toBe(400);
    expect(await put({ claim: { op: "get" } })).toBe(400);
    expect(await put({ claim: { o: "short" } })).toBe(400);
    expect(await put({ claim: { ts: now() - 1000 } })).toBe(401);
    expect(await put({ claim: { t: "hello" } })).toBe(400);
  });

  it("keeps the old map when a replacement is cut short", async () => {
    const id = roomId();
    const owner = authKey();
    await send("PUT", id, { owner, body: bytes("whole") });
    const cut = await send("PUT", id, { owner, body: bytes("cut"), length: 9, claim: { n: 9 } });
    expect(cut.status).toBe(400);
    expect(await (await send("GET", id)).text()).toBe("whole");
    const fresh = roomId();
    expect((await send("PUT", fresh, { owner, body: bytes("cut"), length: 9, claim: { n: 9 } })).status).toBe(400);
    expect((await send("GET", fresh)).status).toBe(404);
  });

  function paused(state: DurableObjectState, id: string) {
    let isPaused = false;
    let reached!: () => void;
    let release!: (fails?: boolean) => void;
    const bucket = {
      put: async (key: string, body: ReadableStream) => {
        const data = await new Response(body).arrayBuffer();
        if (isPaused) {
          isPaused = false;
          const gate = new Promise<boolean>((resolve) => { release = (fails = false) => resolve(fails); });
          reached();
          if (await gate) throw new Error("bucket timeout");
        }
        return env.IMAGES.put(key, data);
      },
      get: (key: string) => env.IMAGES.get(key),
      delete: (keys: string | string[]) => env.IMAGES.delete(keys),
    };
    const drop = new Drop(state, { IMAGES: bucket as unknown as R2Bucket });
    const direct = { ...local, DROP: { idFromName: () => id, get: () => drop } } as unknown as Env;
    return {
      drop, bucket, direct,
      hold: async (options: Options) => {
        const started = new Promise<void>((resolve) => { reached = resolve; });
        isPaused = true;
        const response = send("PUT", id, { ...options, env: direct });
        await started;
        return { response, release };
      },
      text: async () => {
        const response = await send("GET", id, { env: direct });
        return response.status === 200 ? response.text() : response.status;
      },
    };
  }

  for (const fails of [true, false]) {
    it(`keeps a retry when the first upload ${fails ? "fails" : "finishes"} late`, async () => {
      const id = roomId();
      const owner = authKey();
      await runInDurableObject(stub(id), async (_instance, state) => {
        const relay = paused(state, id);
        const first = await relay.hold({ owner, body: bytes("first") });
        expect((await send("PUT", id, { owner, body: bytes("retry"), env: relay.direct })).status).toBe(204);
        expect(await relay.text()).toBe("retry");
        first.release(fails);
        expect((await first.response).status).toBe(fails ? 400 : 204);
        expect(await relay.text()).toBe("retry");
        expect(await stored(id)).toBe(1);
      });
    });
  }

  it("keeps a deleted map deleted when its update finishes late", async () => {
    const id = roomId();
    const owner = authKey();
    await runInDurableObject(stub(id), async (_instance, state) => {
      const relay = paused(state, id);
      await send("PUT", id, { owner, body: bytes("original"), env: relay.direct });
      const update = await relay.hold({ owner, body: bytes("update") });
      expect(await relay.text()).toBe("original");
      expect((await send("DELETE", id, { owner, env: relay.direct })).status).toBe(204);
      expect(await relay.text()).toBe(404);
      update.release();
      expect((await update.response).status).toBe(409);
      expect(await relay.text()).toBe(404);
      expect(await stored(id)).toBe(0);
      expect(await state.storage.getAlarm()).toBeNull();
    });
  });

  it("does not let an update from before a delete touch the map published after it", async () => {
    const id = roomId();
    const owner = authKey();
    await runInDurableObject(stub(id), async (_instance, state) => {
      const relay = paused(state, id);
      const old = await relay.hold({ owner, body: bytes("old") });
      expect((await send("DELETE", id, { owner, env: relay.direct })).status).toBe(204);
      expect((await send("PUT", id, { owner, body: bytes("new"), env: relay.direct })).status).toBe(204);
      old.release();
      expect((await old.response).status).toBe(409);
      expect(await relay.text()).toBe("new");
    });
  });

  it("removes the expired map but lets the renewal in flight finish", async () => {
    const id = roomId();
    const owner = authKey();
    await runInDurableObject(stub(id), async (_instance, state) => {
      const relay = paused(state, id);
      await send("PUT", id, { owner, body: bytes("original"), env: relay.direct });
      const renewal = await relay.hold({ owner, body: bytes("renewed") });
      const record = await state.storage.get<{ expires: number }>("drop");
      await state.storage.put("drop", { ...record, expires: Date.now() - 1 });
      await relay.drop.alarm();
      expect(await relay.text()).toBe(404);
      expect(await stored(id)).toBe(0);
      expect(await state.storage.getAlarm()).toBeGreaterThan(Date.now());
      renewal.release();
      expect((await renewal.response).status).toBe(204);
      expect(await relay.text()).toBe("renewed");
    });
  });

  it("sweeps objects the bucket failed to delete, and uploads that never finished", async () => {
    const id = roomId();
    const owner = authKey();
    await runInDurableObject(stub(id), async (_instance, state) => {
      const relay = paused(state, id);
      await send("PUT", id, { owner, body: bytes("map"), env: relay.direct });
      const remove = vi.spyOn(relay.bucket, "delete").mockRejectedValueOnce(new Error("bucket timeout"));
      expect((await send("DELETE", id, { owner, env: relay.direct })).status).toBe(204);
      expect(remove).toHaveBeenCalledOnce();
      expect(await relay.text()).toBe(404);
      expect(await stored(id)).toBe(1);
      const late = await relay.hold({ owner, body: bytes("late") });
      for (const [key, upload] of await state.storage.list<{ sweep: number }>({ prefix: "upload:" })) {
        await state.storage.put(key, { ...upload, sweep: 0 });
      }
      await relay.drop.alarm();
      expect(await stored(id)).toBe(0);
      late.release();
      expect((await late.response).status).toBe(409);
      expect(await stored(id)).toBe(0);
      expect((await state.storage.list()).size).toBe(0);
    });
  });

  it("limits uploads by address", async () => {
    const limited = { ...local, DROP_LIMITER: { limit: async () => ({ success: false }) } } as unknown as Env;
    expect((await send("PUT", roomId(), { owner: authKey(), body: bytes("map"), env: limited })).status).toBe(429);
  });

  it("requires attestation bound to this map for every operation on a deployed relay", async () => {
    const host = "https://relay.test";
    const id = roomId();
    const owner = authKey();
    const body = bytes("map");
    for (const [method, options] of [["PUT", { owner, body }], ["GET", {}], ["DELETE", { owner }]] as [string, Options][]) {
      expect((await send(method, id, { ...options, host })).status).toBe(403);
      expect((await send(method, id, { ...options, host, evidence: { t: "unknown" } })).status).toBe(403);
    }

    const keys = await assertionKeys();
    const keyId = crypto.getRandomValues(new Uint8Array(32));
    const identity = env.IDENTITY.get(env.IDENTITY.idFromName(b64urlEncode(keyId)));
    await identity.enroll({ ok: true, kind: "appattest", keyId, pubkey: keys.publicKey, counter: 0 });
    const app = await appIdHash("YYM4Z6MU8F", "com.tsubuzaki.CiRCLES");
    const claim = { t: "drop", op: "put", ts: now(), n: body.length, e: now() + DAY, o: b64urlEncode(owner) };
    const evidence = async (scope: string, counter: number) => ({
      t: "appattest", k: b64urlEncode(keyId),
      s: await assertion(keys, app, counter, await sha256(attestInput(scope, bytes(JSON.stringify(claim))))),
    });
    expect((await send("PUT", id, { body, host, claim, evidence: await evidence(`m/${roomId()}`, 1) })).status).toBe(403);
    const proof = await evidence(`m/${id}`, 2);
    expect((await send("PUT", id, { body, host, claim, evidence: proof })).status).toBe(204);
    expect((await send("PUT", id, { body, host, claim, evidence: proof })).status).toBe(403);
  });

  it("shows browsers a page that opens the app, and never the map", async () => {
    const id = roomId();
    await send("PUT", id, { owner: authKey(), body: bytes("sealed-bytes") });
    const page = (headers: HeadersInit = {}, method = "GET") =>
      worker.fetch(new Request(`https://relay.test/m/${id}`, { method, headers }), local);
    const response = await page({ "Accept-Language": "ja-JP,ja;q=0.9,en;q=0.8" });
    expect(response.headers.get("Content-Type")).toContain("text/html");
    const html = await response.text();
    expect(html).toContain('lang="ja"');
    expect(html).toContain(`circles-app://map?i=${id}&k=`);
    expect(html).not.toContain("sealed-bytes");
    expect(await (await page({ "Accept-Language": "zh-TW" })).text()).toContain('lang="zh-Hant"');
    expect(await (await page({ "Accept-Language": "fr" })).text()).toContain('lang="en"');
    expect((await page({}, "HEAD")).status).toBe(200);
    expect((await page({}, "POST")).status).toBe(405);
  });

  it("opens the app with the address both apps read", async () => {
    const open = async (url: string) => {
      const response = await worker.fetch(new Request(url), local);
      const script = /<script[^>]*>([\s\S]*)<\/script>/.exec(await response.text())?.[1] ?? "";
      const elements = { open: { href: "", hidden: true }, body: { textContent: "" } };
      const document = { getElementById: (id: keyof typeof elements) => elements[id] };
      new Function("location", "document", script)(new URL(url), document);
      return elements.open;
    };
    expect(await open(link.webURL)).toEqual({ href: link.appURL, hidden: false });
    expect((await open(link.webURL.split("#")[0]!)).hidden).toBe(true);
    expect((await open(`${link.webURL}${"A".repeat(21)}`)).hidden).toBe(true);
  });

  it("lets iOS open complete map links and individual gallery listings in the app", async () => {
    const response = await worker.fetch(new Request("https://relay.test/.well-known/apple-app-site-association"), local);
    expect(response.headers.get("Content-Type")).toContain("application/json");
    expect(await response.json()).toEqual({
      applinks: {
        details: [{
          appIDs: ["YYM4Z6MU8F.com.tsubuzaki.CiRCLES"],
          components: [
            { "/": "/m/*", "#": "??????????????????????" },
            { "/": "/gallery/????????????????????????????????" },
          ],
        }],
      },
    });
  });
});
