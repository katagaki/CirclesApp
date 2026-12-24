import { env, runDurableObjectAlarm, runInDurableObject, SELF } from "cloudflare:test";
import { describe, expect, it } from "vitest";
import { Client, authKey, helloFrame, record, roomId } from "./client";
import { IMAGE_TTL_MS, MAX_IMAGE_BYTES, type Room } from "../src/room";
import worker from "../src/index";

async function join(
  room: string,
  key: Uint8Array,
  device: string,
  vector: { [device: string]: number } = {},
  register = false,
): Promise<Client> {
  const client = await Client.connect(room);
  client.send(await helloFrame(key, device, vector, register ? { register: key } : {}));
  return client;
}

function stub(room: string): DurableObjectStub<Room> {
  return env.ROOM.get(env.ROOM.idFromName(room));
}

function tables(state: DurableObjectState): unknown[] {
  return state.storage.sql
    .exec("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE '\\_%' ESCAPE '\\'")
    .toArray()
    .map((row) => row.name);
}

function state(room: string): Promise<{ tables: unknown[]; alarm: number | null }> {
  return runInDurableObject(stub(room), async (_instance: Room, state: DurableObjectState) => ({
    tables: tables(state),
    alarm: await state.storage.getAlarm(),
  }));
}

async function stored(room: string, device: string, seq: number): Promise<void> {
  for (let attempt = 0; attempt < 150; attempt++) {
    const arrived = await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) =>
      state.storage.sql.exec("SELECT 1 FROM ops WHERE device = ? AND seq = ? LIMIT 1", device, seq).toArray().length > 0,
    );
    if (arrived) return;
    await new Promise((resolve) => setTimeout(resolve, 20));
  }
  throw new Error(`the relay never stored ${device}/${seq}`);
}

describe("routing", () => {
  it("serves health and rejects everything else", async () => {
    expect((await SELF.fetch("https://relay.test/health")).status).toBe(200);
    const home = await SELF.fetch("https://relay.test/", { redirect: "manual" });
    expect(home.status).toBe(302);
    expect(home.headers.get("Location")).toBe("https://github.com/katagaki/CirclesApp");
    expect((await SELF.fetch("https://relay.test/?x=1")).status).toBe(400);
    expect((await SELF.fetch("https://relay.test/r/nothex")).status).toBe(400);
    const upgrade = { headers: { Upgrade: "websocket" } };
    expect((await SELF.fetch(`https://relay.test/r/${roomId()}`, upgrade)).status).toBe(401);
    expect((await SELF.fetch(`https://relay.test/r/${roomId()}`)).status).toBe(400);
  });
});

describe("fan-out", () => {
  it("delivers a record to peers but not the sender", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    expect(await a.next()).toEqual({ t: "ops", o: [] });
    const b = await join(room, key, "bbbbbbbb");
    expect(await b.next()).toEqual({ t: "ops", o: [] });

    const op = await record(key, "aaaaaaaa", 1, "sealed-one");
    a.send({ t: "ops", o: [op] });

    expect(await b.next()).toEqual({ t: "ops", o: [op] });
    await a.quiet();
  });

  it("sends only the records a version vector lacks", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    const b = await join(room, key, "bbbbbbbb");
    await b.next();
    const ops = [
      await record(key, "aaaaaaaa", 1, "one"),
      await record(key, "aaaaaaaa", 2, "two"),
      await record(key, "aaaaaaaa", 3, "three"),
    ];
    a.send({ t: "ops", o: ops });
    await b.next();

    const late = await join(room, key, "cccccccc", { aaaaaaaa: 2 });
    expect(await late.next()).toEqual({ t: "ops", o: [ops[2]] });
    await late.quiet();
  });

  it("tells a device how much of its own history it already holds", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    const firstReply = JSON.parse(await first.nextRaw());
    expect(firstReply).toEqual({ t: "held", n: 0 });
    first.send({
      t: "ops",
      o: [
        await record(key, "aaaaaaaa", 1, "one"),
        await record(key, "aaaaaaaa", 2, "two"),
        await record(key, "aaaaaaaa", 4, "four"),
      ],
    });
    await stored(room, "aaaaaaaa", 4);

    const again = await join(room, key, "aaaaaaaa", { aaaaaaaa: 4 });
    expect(JSON.parse(await again.nextRaw())).toEqual({ t: "held", n: 2 });
    expect(await again.next()).toEqual({ t: "ops", o: [] });
  });

  it("ignores a re-sent record and does not fan it out", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    const b = await join(room, key, "bbbbbbbb");
    await b.next();

    const op = await record(key, "aaaaaaaa", 7, "sealed");
    a.send({ t: "ops", o: [op] });
    expect(await b.next()).toEqual({ t: "ops", o: [op] });

    a.send({ t: "ops", o: [op] });
    await b.quiet();
  });
});

describe("device ids", () => {
  const LONG = "0123456789abcdef0123456789abcdef";

  it("relays between 8 and 32 hex devices in one room", async () => {
    const room = roomId();
    const key = authKey();
    const short = await join(room, key, "aaaaaaaa", {}, true);
    expect(await short.next()).toEqual({ t: "ops", o: [] });
    const long = await join(room, key, LONG);
    expect(await long.next()).toEqual({ t: "ops", o: [] });

    const fromLong = await record(key, LONG, 1, "from-long");
    long.send({ t: "ops", o: [fromLong] });
    expect(await short.next()).toEqual({ t: "ops", o: [fromLong] });

    const fromShort = await record(key, "aaaaaaaa", 1, "from-short");
    short.send({ t: "ops", o: [fromShort] });
    expect(await long.next()).toEqual({ t: "ops", o: [fromShort] });
  });

  it("refuses any other length", async () => {
    const room = roomId();
    const key = authKey();
    const client = await join(room, key, "abcdef012345", {}, true);
    expect(await client.next()).toMatchObject({ t: "err", c: "proto" });
  });
});

describe("images", () => {
  const url = (room: string, id: string) => `http://localhost/r/${room}/i/${id}`;
  const fetchImage = (room: string, id: string, init?: RequestInit) =>
    worker.fetch(new Request(url(room, id), init), env as never);

  async function members() {
    const room = roomId();
    const key = authKey();
    const owner = await join(room, key, "aaaaaaaa", {}, true);
    await owner.next();
    const peer = await join(room, key, "bbbbbbbb");
    await peer.next();
    return { room, owner, peer };
  }

  async function slot(client: Client, size: number): Promise<string> {
    client.send({ t: "img", n: size, c: 1 });
    const frame = await client.next();
    expect(frame.t).toBe("img");
    return frame.i;
  }

  it("stores, serves and deletes an image once every other member has it", async () => {
    const { room, owner, peer } = await members();
    const bytes = new Uint8Array([1, 2, 3, 4]);
    const id = await slot(owner, 4);
    const put = await fetchImage(room, id, { method: "PUT", body: bytes, headers: { "Content-Length": "4" } });
    expect(put.status).toBe(204);
    const got = await fetchImage(room, id);
    expect(new Uint8Array(await got.arrayBuffer())).toEqual(bytes);
    peer.send({ t: "got", i: id });
    await peer.quiet();
    expect((await fetchImage(room, id)).status).toBe(404);
    expect(await env.IMAGES.get(id)).toBe(null);
  });

  it("keeps an image while another member still lacks it", async () => {
    const { room, owner } = await members();
    const id = await slot(owner, 2);
    await fetchImage(room, id, { method: "PUT", body: new Uint8Array(2), headers: { "Content-Length": "2" } });
    owner.send({ t: "got", i: id });
    await owner.quiet();
    expect((await fetchImage(room, id)).status).toBe(200);
  });

  it("refuses an oversized image by its header, before reading the body", async () => {
    const { room, owner } = await members();
    const id = await slot(owner, 4);
    let pulled = false;
    const body = new ReadableStream({ pull() { pulled = true; } }, { highWaterMark: 0 });
    const response = await worker.fetch(
      new Request(url(room, id), {
        method: "PUT",
        body,
        headers: { "Content-Length": String(MAX_IMAGE_BYTES + 1) },
        duplex: "half",
      } as RequestInit),
      env as never,
    );
    expect(response.status).toBe(413);
    expect(pulled).toBe(false);
  });

  it("refuses a slot larger than the limit", async () => {
    const { owner } = await members();
    owner.send({ t: "img", n: MAX_IMAGE_BYTES + 1, c: 7 });
    expect(await owner.next()).toEqual({ t: "img", c: 7, e: "size" });
  });

  it("refuses a body that does not match its slot or its claimed length", async () => {
    const { room, owner } = await members();
    const id = await slot(owner, 4);
    const wrongSlot = await fetchImage(room, id, { method: "PUT", body: new Uint8Array(3), headers: { "Content-Length": "3" } });
    expect(wrongSlot.status).toBe(413);
    const lying = new ReadableStream({
      start(controller) { controller.enqueue(new Uint8Array(9)); controller.close(); },
    });
    const response = await stub(room).fetch(new Request(url(room, id), {
      method: "PUT",
      body: lying,
      headers: { "Content-Length": "4" },
      duplex: "half",
    } as RequestInit));
    expect(response.status).toBe(400);
    expect(await env.IMAGES.get(id)).toBe(null);
  });

  it("refuses an unknown image and a second upload", async () => {
    const { room, owner } = await members();
    expect((await fetchImage(room, "0".repeat(32))).status).toBe(404);
    const id = await slot(owner, 1);
    const init = { method: "PUT", body: new Uint8Array(1), headers: { "Content-Length": "1" } };
    await fetchImage(room, id, init);
    expect((await fetchImage(room, id, init)).status).toBe(409);
  });

  it("expires an unclaimed image without ending the room", async () => {
    const { room, owner } = await members();
    const id = await slot(owner, 1);
    await fetchImage(room, id, { method: "PUT", body: new Uint8Array(1), headers: { "Content-Length": "1" } });
    await runInDurableObject(stub(room), async (instance: Room, state: DurableObjectState) => {
      state.storage.sql.exec("UPDATE images SET created = ?", Date.now() - IMAGE_TTL_MS - 1);
      await instance.alarm();
      expect(await state.storage.getAlarm()).not.toBe(null);
    });
    expect((await fetchImage(room, id)).status).toBe(404);
    expect(await env.IMAGES.get(id)).toBe(null);
    expect((await state(room)).tables).toContain("ops");
  });

  it("removes stored images when the room expires", async () => {
    const { room, owner } = await members();
    const id = await slot(owner, 1);
    await fetchImage(room, id, { method: "PUT", body: new Uint8Array(1), headers: { "Content-Length": "1" } });
    await runInDurableObject(stub(room), async (instance: Room, state: DurableObjectState) => {
      await state.storage.put("expires", 0);
      await instance.alarm();
    });
    expect(await env.IMAGES.get(id)).toBe(null);
  });
});

describe("authentication", () => {
  it("closes with 4004 on a bad record tag and stores nothing", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();

    const forged = await record(authKey(), "aaaaaaaa", 1, "forged");
    a.send({ t: "ops", o: [forged] });
    expect((await a.closure()).code).toBe(4004);

    const b = await join(room, key, "bbbbbbbb");
    expect(await b.next()).toEqual({ t: "ops", o: [] });
  });

  it("rejects a stale hello", async () => {
    const room = roomId();
    const key = authKey();
    const client = await Client.connect(room);
    client.send(
      await helloFrame(key, "aaaaaaaa", {}, { register: key, ts: Math.floor(Date.now() / 1000) - 301 }),
    );
    expect((await client.closure()).code).toBe(4004);
  });

  it("refuses a replayed hello without displacing the socket that sent it", async () => {
    const room = roomId();
    const key = authKey();
    const hello = await helloFrame(key, "aaaaaaaa", {}, { register: key });
    const original = await Client.connect(room);
    original.send(hello);
    expect(await original.next()).toEqual({ t: "ops", o: [] });

    const replay = await Client.connect(room);
    replay.send(hello);
    expect(await replay.closure()).toEqual({ code: 4004, reason: "auth" });
    expect(await replay.nextRaw()).toContain("replayed hello");
    await original.quiet();
    expect(original.closed).toBe(null);
  });

  it("accepts a different hello from the same device in the same second", async () => {
    const room = roomId();
    const key = authKey();
    const ts = Math.floor(Date.now() / 1000);
    const first = await Client.connect(room);
    first.send(await helloFrame(key, "aaaaaaaa", {}, { register: key, ts }));
    await first.next();
    const second = await Client.connect(room);
    second.send(await helloFrame(key, "aaaaaaaa", {}, { ts, push: { pl: "fcm", tk: "token" } }));
    expect(await second.next()).toEqual({ t: "ops", o: [] });
  });

  it("forgets accepted hellos once they are too old to pass the skew check", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    await first.next();
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      state.storage.sql.exec("UPDATE hellos SET ts = ts - 301");
    });
    const second = await join(room, key, "bbbbbbbb");
    await second.next();
    const remaining = await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) =>
      Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM hellos").one().c),
    );
    expect(remaining).toBe(1);
  });

  it("tells a hello for an unknown room to resend with the key", async () => {
    const room = roomId();
    const client = await Client.connect(room);
    client.send(await helloFrame(authKey(), "aaaaaaaa"));
    expect((await client.closure()).code).toBe(4006);
  });

  it("lets a client back in with its key after the room expires", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    await first.next();
    await runInDurableObject(stub(room), async (instance: Room, state: DurableObjectState) => {
      await state.storage.put("expires", 0);
      await instance.alarm();
    });

    const stale = await Client.connect(room);
    stale.send(await helloFrame(key, "aaaaaaaa"));
    expect((await stale.closure()).code).toBe(4006);

    const retried = await join(room, key, "aaaaaaaa", {}, true);
    expect(await retried.next()).toEqual({ t: "ops", o: [] });
  });

  it("keeps the first registered key when a later hello offers another", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    await first.next();

    const other = authKey();
    const intruder = await Client.connect(room);
    intruder.send(await helloFrame(other, "bbbbbbbb", {}, { register: other }));
    expect((await intruder.closure()).code).toBe(4004);

    const legitimate = await join(room, key, "cccccccc");
    expect(await legitimate.next()).toEqual({ t: "ops", o: [] });
  });
});

describe("limits", () => {
  it("closes 4002 on an oversized frame", async () => {
    const room = roomId();
    const key = authKey();
    const client = await join(room, key, "aaaaaaaa", {}, true);
    await client.next();
    client.send(JSON.stringify({ t: "hello", pad: "x".repeat(4200) }));
    expect((await client.closure()).code).toBe(4002);
  });

  it("closes 4002 on more than 32 records in a frame", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    const op = await record(key, "aaaaaaaa", 1, "x");
    a.send({ t: "ops", o: Array.from({ length: 33 }, () => op) });
    expect((await a.closure()).code).toBe(4002);
  });

  it("closes 4001 when a socket exceeds its message rate", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    for (let seq = 1; seq <= 25 && !a.closed; seq++) {
      a.send({ t: "ops", o: [await record(key, "aaaaaaaa", seq, `op-${seq}`)] });
    }
    expect((await a.closure()).code).toBe(4001);
  });

  it("closes 4003 on the ninth device in a room", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    await first.next();
    for (let i = 1; i < 8; i++) {
      const member = await join(room, key, `0000000${i}`);
      await member.next();
    }
    const overflow = await join(room, key, "99999999");
    expect((await overflow.closure()).code).toBe(4003);
  });

  it("rejects unauthenticated upgrades without occupying room sockets", async () => {
    const room = roomId();
    for (let i = 0; i < 8; i++) {
      const response = await SELF.fetch(`https://relay.test/r/${room}`, { headers: { Upgrade: "websocket" } });
      expect(response.status).toBe(401);
      expect(response.webSocket).toBeNull();
    }
    const key = authKey();
    const member = await join(room, key, "aaaaaaaa", {}, true);
    expect(await member.next()).toEqual({ t: "ops", o: [] });
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      expect(state.getWebSockets().length).toBe(1);
      expect(state.getWebSockets()[0].deserializeAttachment().d).toBe("aaaaaaaa");
    });
  });

  it("replaces a device's older socket when it says hello again", async () => {
    const room = roomId();
    const key = authKey();
    const stale = await join(room, key, "aaaaaaaa", {}, true);
    await stale.next();
    const fresh = await join(room, key, "aaaaaaaa");
    expect(await fresh.next()).toEqual({ t: "ops", o: [] });
    expect((await stale.closure()).code).toBe(4007);
    expect(fresh.closed).toBe(null);
  });

  it("does not count records it already holds against the cap", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    let seq = 1;
    let first: { d: string; n: number; b: string; a: string } | null = null;
    for (let frame = 0; frame < 16; frame++) {
      const size = frame === 15 ? 20 : 32;
      const ops = [];
      for (let i = 0; i < size; i++) {
        const entry = await record(key, "aaaaaaaa", seq++, `o${seq}`);
        ops.push(entry);
        first ??= entry;
      }
      a.send({ t: "ops", o: ops });
    }
    await stored(room, "aaaaaaaa", seq - 1);

    const b = await join(room, key, "bbbbbbbb", { aaaaaaaa: 500 }, false);
    expect(await b.next()).toEqual({ t: "ops", o: [] });

    a.send({ t: "ops", o: [first!] });
    const probe = await record(key, "aaaaaaaa", seq, "probe");
    a.send({ t: "ops", o: [probe] });

    // A record the room already holds is not fresh, so it does not consume capacity.
    // The genuinely new probe is rejected without deleting any reconstructive history.
    expect((await a.closure()).code).toBe(4005);
    await b.quiet();
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      expect(Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM ops").one().c)).toBe(500);
      const held = state.storage.sql.exec("SELECT seq FROM ops ORDER BY seq").toArray().map((row) => Number(row.seq));
      expect(held[0]).toBe(1);
      expect(held[held.length - 1]).toBe(seq - 1);
    });
  });

  it("refuses a new device once the room has registered its device cap", async () => {
    const room = roomId();
    const key = authKey();
    const first = await join(room, key, "aaaaaaaa", {}, true);
    await first.next();
    first.send({ t: "bye" });
    await first.closure();
    for (let i = 1; i < 16; i++) {
      const member = await join(room, key, i.toString(16).padStart(8, "0"));
      await member.next();
      member.send({ t: "bye" });
      await member.closure();
    }
    const overflow = await join(room, key, "99999999");
    expect((await overflow.closure()).code).toBe(4003);
    const returning = await join(room, key, "aaaaaaaa");
    expect(await returning.next()).toEqual({ t: "ops", o: [] });
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      expect(Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM devices").one().c)).toBe(16);
    });
  });

  it("lets other devices keep writing after one device reaches its quota", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    let seq = 1;
    for (let frame = 0; frame < 16; frame++) {
      const size = frame === 15 ? 20 : 32;
      const ops = [];
      for (let i = 0; i < size; i++) ops.push(await record(key, "aaaaaaaa", seq++, `o${seq}`));
      a.send({ t: "ops", o: ops });
    }
    a.send({ t: "ops", o: [await record(key, "aaaaaaaa", seq, "overflow")] });
    expect((await a.closure()).code).toBe(4005);

    const b = await join(room, key, "bbbbbbbb", { aaaaaaaa: 500 });
    expect(await b.next()).toEqual({ t: "ops", o: [] });
    b.send({ t: "ops", o: [await record(key, "bbbbbbbb", 1, "after")] });
    await stored(room, "bbbbbbbb", 1);
    expect(b.closed).toBe(null);
  });

  it("rejects new records rather than evicting history once a device reaches its quota", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    let seq = 1;
    for (let frame = 0; frame < 16; frame++) {
      const size = frame === 15 ? 20 : 32;
      const ops = [];
      for (let i = 0; i < size; i++) ops.push(await record(key, "aaaaaaaa", seq++, `o${seq}`));
      a.send({ t: "ops", o: ops });
    }
    a.send({ t: "ops", o: [await record(key, "aaaaaaaa", seq, "overflow")] });
    expect((await a.closure()).code).toBe(4005);
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      expect(Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM ops").one().c)).toBe(500);
      const held = state.storage.sql.exec("SELECT seq FROM ops ORDER BY seq").toArray();
      expect(Number(held[held.length - 1].seq)).toBe(seq - 1);
      expect(held.some((row) => Number(row.seq) === 1)).toBe(true);
    });
  });
});

describe("record authorship", () => {
  it("rejects sequence zero to match both client protocols", async () => {
    const room = roomId();
    const key = authKey();
    const client = await join(room, key, "aaaaaaaa", {}, true);
    await client.next();
    client.send({ t: "ops", o: [await record(key, "aaaaaaaa", 0, "zero")] });
    expect((await client.closure()).code).toBe(4002);
  });

  it("closes 4004 on a record claiming another device", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    a.send({ t: "ops", o: [await record(key, "bbbbbbbb", 5, "squat")] });
    expect((await a.closure()).code).toBe(4004);
  });

  it("does not let a squatted seq erase the real record", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    const b = await join(room, key, "bbbbbbbb");
    await b.next();

    b.send({ t: "ops", o: [await record(key, "aaaaaaaa", 5, "squat")] });
    expect((await b.closure()).code).toBe(4004);

    const real = await record(key, "aaaaaaaa", 5, "real");
    a.send({ t: "ops", o: [real] });
    await stored(room, "aaaaaaaa", 5);
    const late = await join(room, key, "cccccccc");
    expect(await late.next()).toEqual({ t: "ops", o: [real] });
  });

  it("rejects a room member claiming a registered device without its device key", async () => {
    const room = roomId();
    const key = authKey();
    const owner = await join(room, key, "aaaaaaaa", {}, true);
    await owner.next();

    const impostor = await Client.connect(room);
    impostor.send(await helloFrame(key, "aaaaaaaa", {}, { deviceKey: authKey() }));
    expect((await impostor.closure()).code).toBe(4004);
  });
});

describe("hibernation", () => {
  it("keeps every piece of connection state outside the instance", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    a.send({ t: "ops", o: [await record(key, "aaaaaaaa", 1, "before")] });
    await new Promise((resolve) => setTimeout(resolve, 50));

    await runInDurableObject(stub(room), (instance: Room, state: DurableObjectState) => {
      expect(Object.keys(instance).filter((k) => k !== "ctx" && k !== "env" && k !== "sql")).toEqual([]);
      const sockets = state.getWebSockets();
      expect(sockets.length).toBe(1);
      expect((sockets[0].deserializeAttachment() as { d: string }).d).toBe("aaaaaaaa");
      expect(Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM room").one().c)).toBe(1);
      expect(Number(state.storage.sql.exec("SELECT COUNT(*) AS c FROM ops").one().c)).toBe(1);
    });

    const b = await join(room, key, "bbbbbbbb");
    const caught = await b.next();
    expect(caught.o.length).toBe(1);
  });

  it("answers a ping without running the message handler", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    a.ws.send("ping");
    expect(await a.nextRaw()).toBe("pong");
    expect(a.closed).toBe(null);
  });
});

describe("lifetime", () => {
  it("extends the alarm to the room lifetime once a key is registered", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    await runInDurableObject(stub(room), async (_instance: Room, state: DurableObjectState) => {
      const alarm = await state.storage.getAlarm();
      expect(alarm! - Date.now()).toBeGreaterThan(47 * 60 * 60 * 1000);
    });
  });

  it("clears the room when the alarm fires", async () => {
    const room = roomId();
    const key = authKey();
    const a = await join(room, key, "aaaaaaaa", {}, true);
    await a.next();
    a.send({ t: "ops", o: [await record(key, "aaaaaaaa", 1, "doomed")] });
    await new Promise((resolve) => setTimeout(resolve, 50));

    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => state.storage.put("expires", 0));
    expect(await runDurableObjectAlarm(stub(room))).toBe(true);
    await runInDurableObject(stub(room), (_instance: Room, state: DurableObjectState) => {
      expect(tables(state)).toEqual([]);
    });
    expect((await state(room)).alarm).toBe(null);
    expect((await a.closure()).code).toBe(1001);
  });

  it("leaves no storage behind for hellos that never register a room", async () => {
    const room = roomId();
    const unknown = await Client.connect(room);
    unknown.send(await helloFrame(authKey(), "aaaaaaaa"));
    expect((await unknown.closure()).code).toBe(4006);

    const forged = await Client.connect(room);
    const frame = await helloFrame(authKey(), "aaaaaaaa", {}, { register: authKey() });
    forged.send(frame);
    expect((await forged.closure()).code).toBe(4004);

    expect(await state(room)).toEqual({ tables: [], alarm: null });
  });
});
