import { DurableObject } from "cloudflare:workers";
import { type JsonObject, readDrop, rejection } from "./admission";
import { b64urlDecode, timingSafeEqual } from "./proto";

export const MAX_DROP_BYTES = 10 * 1024 * 1024;
export const MAX_DROP_TTL_SECONDS = 91 * 24 * 60 * 60;
export const DROP_SKEW_SECONDS = 300;

const METHODS: { [method: string]: string } = { PUT: "put", GET: "get", DELETE: "del" };
const RECORD_KEY = "drop";
const UPLOAD_PREFIX = "upload:";
const UPLOAD_SWEEP_MS = 60 * 60 * 1000;

interface DropRecord {
  id: string;
  owner: Uint8Array;
  expires: number;
  started: number;
  published: number;
  object?: string;
}

interface Upload {
  sweep: number;
  record?: string;
}

export function ownerKey(claim: JsonObject): Uint8Array | null {
  const key = b64urlDecode(claim.o);
  return key?.length === 32 ? key : null;
}

export function checkClaim(request: Request, claim: JsonObject): Response | null {
  const now = Math.floor(Date.now() / 1000);
  if (METHODS[request.method] !== claim.op) return rejection(400, "proto", "claim does not match the request");
  if (!Number.isSafeInteger(claim.ts)) return rejection(400, "proto", "bad timestamp");
  if (Math.abs(now - (claim.ts as number)) > DROP_SKEW_SECONDS) return rejection(401, "auth", "stale claim");
  return null;
}

export function checkDrop(request: Request, claim: JsonObject): Response | null {
  const invalid = checkClaim(request, claim);
  if (invalid) return invalid;
  const now = Math.floor(Date.now() / 1000);
  if (claim.op !== "get" && !ownerKey(claim)) return rejection(400, "proto", "bad owner key");
  if (claim.op !== "put") return null;
  const length = Number(request.headers.get("Content-Length") ?? NaN);
  if (!Number.isSafeInteger(length) || length <= 0) return rejection(411, "proto", "content length required");
  if (length > MAX_DROP_BYTES) return rejection(413, "size", "map too large");
  if (length !== claim.n) return rejection(400, "proto", "size does not match the claim");
  const expires = claim.e;
  if (!Number.isSafeInteger(expires) || (expires as number) <= now || (expires as number) > now + MAX_DROP_TTL_SECONDS) {
    return rejection(400, "proto", "bad expiry");
  }
  return null;
}

export class Drop extends DurableObject<{ IMAGES: R2Bucket }> {
  private get kv(): SyncKvStorage {
    return this.ctx.storage.kv;
  }

  private get record(): DropRecord | undefined {
    return this.kv.get<DropRecord>(RECORD_KEY);
  }

  override async fetch(request: Request): Promise<Response> {
    const claim = readDrop(request)?.frame;
    if (!claim) return rejection(400, "proto", "claim required");
    if (request.method === "GET") return this.serve();
    const key = ownerKey(claim);
    if (!key) return rejection(400, "proto", "bad owner key");
    const record = this.record;
    if (record && !timingSafeEqual(record.owner, key)) return rejection(409, "owner", "not the owner of this map");
    if (request.method === "PUT") return this.store(request, key, (claim.e as number) * 1000);
    if (!record) return rejection(404, "unknown", "no such map");
    this.kv.delete(RECORD_KEY);
    await this.discard(record.object);
    return new Response(null, { status: 204 });
  }

  override async alarm(): Promise<void> {
    const now = Date.now();
    const swept: string[] = [];
    for (const [key, upload] of this.kv.list<Upload>({ prefix: UPLOAD_PREFIX })) {
      if (upload.sweep > now) continue;
      this.kv.put(key, { sweep: upload.sweep });
      swept.push(key);
    }
    const record = this.record;
    if (record && record.expires <= now) {
      this.kv.put(RECORD_KEY, { ...record, object: undefined });
      if (record.object) {
        this.kv.put(UPLOAD_PREFIX + record.object, { sweep: now });
        swept.push(UPLOAD_PREFIX + record.object);
      }
    }
    if (swept.length > 0) await this.env.IMAGES.delete(swept.map((key) => key.slice(UPLOAD_PREFIX.length)));
    for (const key of swept) this.kv.delete(key);
    await this.schedule();
  }

  private async serve(): Promise<Response> {
    let name: string | undefined;
    while (true) {
      const record = this.record;
      if (!record?.object || record.expires <= Date.now() || record.object === name) break;
      name = record.object;
      const object = await this.env.IMAGES.get(name);
      if (!object) continue;
      return new Response(object.body, {
        headers: { "Content-Length": String(object.size), "Cache-Control": "no-store" },
      });
    }
    return rejection(404, "unknown", "no such map");
  }

  private async store(request: Request, key: Uint8Array, expires: number): Promise<Response> {
    if (!request.body) return rejection(400, "proto", "body required");
    const name = `m/${this.ctx.id.name ?? this.ctx.id.toString()}/${crypto.randomUUID()}`;
    const { id, started } = this.begin(name, key, expires);
    await this.schedule();
    const verified = new FixedLengthStream(Number(request.headers.get("Content-Length")));
    const piped = request.body.pipeTo(verified.writable);
    try {
      await Promise.all([this.env.IMAGES.put(name, verified.readable), piped]);
    } catch {
      // A failed write can still land in the bucket later, so the sweep checks for it.
      this.kv.put(UPLOAD_PREFIX + name, { sweep: Date.now() + UPLOAD_SWEEP_MS });
      await this.schedule();
      return rejection(400, "proto", "body did not match its length");
    }
    const record = this.record;
    const isCurrent = record?.id === id && this.kv.get<Upload>(UPLOAD_PREFIX + name)?.record === id;
    if (!isCurrent) {
      await this.discard(name);
      return rejection(409, "stale", "map was deleted during the upload");
    }
    if (record.published > started) {
      await this.discard(name);
      return new Response(null, { status: 204 });
    }
    this.kv.put(RECORD_KEY, { ...record, expires, published: started, object: name });
    this.kv.delete(UPLOAD_PREFIX + name);
    await this.discard(record.object);
    return new Response(null, { status: 204 });
  }

  private begin(name: string, key: Uint8Array, expires: number): DropRecord {
    const current = this.record ?? { id: crypto.randomUUID(), owner: key, expires, started: 0, published: 0 };
    const record = { ...current, started: current.started + 1 };
    this.kv.put(RECORD_KEY, record);
    this.kv.put(UPLOAD_PREFIX + name, { sweep: Date.now() + UPLOAD_SWEEP_MS, record: record.id });
    return record;
  }

  private isUploading(record: DropRecord): boolean {
    return [...this.kv.list<Upload>({ prefix: UPLOAD_PREFIX })].some(([, upload]) => upload.record === record.id);
  }

  /** Lists the object for sweeping before deleting it, so the alarm retries if the bucket fails. */
  private async discard(name: string | undefined): Promise<void> {
    if (name) this.kv.put(UPLOAD_PREFIX + name, { sweep: Date.now() + UPLOAD_SWEEP_MS });
    await this.schedule();
    if (!name) return;
    try {
      await this.env.IMAGES.delete(name);
    } catch (error) {
      console.warn(`relay: map cleanup deferred: ${error}`);
      return;
    }
    this.kv.delete(UPLOAD_PREFIX + name);
    await this.schedule();
  }

  private async schedule(): Promise<void> {
    const record = this.record;
    const times = [...this.kv.list<Upload>({ prefix: UPLOAD_PREFIX })].map(([, upload]) => upload.sweep);
    if (record?.object) times.push(record.expires);
    else if (record && !this.isUploading(record)) this.kv.delete(RECORD_KEY);
    if (times.length > 0) await this.ctx.storage.setAlarm(Math.min(...times));
    else await this.ctx.storage.deleteAll();
  }
}
