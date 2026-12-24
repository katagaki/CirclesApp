import { DurableObject } from "cloudflare:workers";
import { type JsonObject, readDrop, rejection } from "./admission";
import { b64urlDecode, timingSafeEqual } from "./proto";

export const MAX_DROP_BYTES = 10 * 1024 * 1024;
export const MAX_DROP_TTL_SECONDS = 91 * 24 * 60 * 60;
export const DROP_SKEW_SECONDS = 300;

const METHODS: { [method: string]: string } = { PUT: "put", GET: "get", DELETE: "del" };
const RECORD_KEY = "drop";

interface DropRecord {
  owner: Uint8Array;
  expires: number;
  stored: boolean;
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
  private get key(): string {
    return `m/${this.ctx.id.name ?? this.ctx.id.toString()}`;
  }

  override async fetch(request: Request): Promise<Response> {
    const claim = readDrop(request)?.frame;
    if (!claim) return rejection(400, "proto", "claim required");
    const record = await this.ctx.storage.get<DropRecord>(RECORD_KEY);
    if (request.method === "GET") return this.serve(record);
    const key = ownerKey(claim);
    if (!key) return rejection(400, "proto", "bad owner key");
    if (record && !timingSafeEqual(record.owner, key)) return rejection(409, "owner", "not the owner of this map");
    if (request.method === "PUT") return this.store(request, record, key, (claim.e as number) * 1000);
    if (!record) return rejection(404, "unknown", "no such map");
    await this.clear();
    return new Response(null, { status: 204 });
  }

  override async alarm(): Promise<void> {
    const record = await this.ctx.storage.get<DropRecord>(RECORD_KEY);
    if (record && record.expires > Date.now()) {
      await this.ctx.storage.setAlarm(record.expires);
      return;
    }
    await this.clear();
  }

  private async serve(record: DropRecord | undefined): Promise<Response> {
    const object = record?.stored && record.expires > Date.now() ? await this.env.IMAGES.get(this.key) : null;
    if (!object) return rejection(404, "unknown", "no such map");
    return new Response(object.body, {
      headers: { "Content-Length": String(object.size), "Cache-Control": "no-store" },
    });
  }

  private async store(
    request: Request,
    record: DropRecord | undefined,
    key: Uint8Array,
    expires: number,
  ): Promise<Response> {
    if (!request.body) return rejection(400, "proto", "body required");
    if (!record) await this.save({ owner: key, expires, stored: false });
    const verified = new FixedLengthStream(Number(request.headers.get("Content-Length")));
    const piped = request.body.pipeTo(verified.writable);
    try {
      await Promise.all([this.env.IMAGES.put(this.key, verified.readable), piped]);
    } catch {
      if (!record?.stored) await this.clear();
      return rejection(400, "proto", "body did not match its length");
    }
    await this.save({ owner: key, expires, stored: true });
    return new Response(null, { status: 204 });
  }

  private async save(record: DropRecord): Promise<void> {
    await this.ctx.storage.put(RECORD_KEY, record);
    await this.ctx.storage.setAlarm(record.expires);
  }

  private async clear(): Promise<void> {
    await this.env.IMAGES.delete(this.key);
    await this.ctx.storage.deleteAlarm();
    await this.ctx.storage.deleteAll();
  }
}
