import { DurableObject } from "cloudflare:workers";
import { areaCount, type GalleryMap } from "./galleryMap";
import { timingSafeEqual } from "./proto";

export const MAX_PENDING = 300;
const MAX_REPORTS = 20;

export type GalleryStatus = "pending" | "approved" | "rejected";

export interface GallerySummary {
  id: string;
  name: string;
  eventDate: string;
  maps: number;
  areas: number;
  updated: number;
}

export interface PendingMap {
  id: string;
  draft: string;
  submitted: number;
  isUpdate: boolean;
}

export interface Report {
  id: string;
  name: string;
  reason: string;
  created: number;
}

type EntryRow = { owner: ArrayBuffer; live: string | null; draft: string | null; submitted: number; rejected: number };
type SummaryRow = { id: string; name: string; event_date: string; maps: number; areas: number; updated: number };

export class Gallery extends DurableObject {
  constructor(ctx: DurableObjectState, env: object) {
    super(ctx, env as never);
    ctx.storage.sql.exec(`
      CREATE TABLE IF NOT EXISTS entries (
        id TEXT PRIMARY KEY, owner BLOB NOT NULL, live TEXT, draft TEXT,
        submitted INTEGER NOT NULL, rejected INTEGER NOT NULL DEFAULT 0,
        name TEXT, event_date TEXT, maps INTEGER, areas INTEGER, updated INTEGER
      );
      CREATE INDEX IF NOT EXISTS by_date ON entries (event_date);
      CREATE TABLE IF NOT EXISTS reports (id TEXT NOT NULL, reason TEXT NOT NULL, created INTEGER NOT NULL);
    `);
  }

  private entry(id: string): EntryRow | undefined {
    return this.ctx.storage.sql
      .exec<EntryRow>("SELECT owner, live, draft, submitted, rejected FROM entries WHERE id = ?", id)
      .toArray()[0];
  }

  private owns(entry: EntryRow, owner: Uint8Array): boolean {
    return timingSafeEqual(new Uint8Array(entry.owner), owner);
  }

  submit(id: string, owner: Uint8Array, draft: string): "ok" | "owner" | "full" {
    const entry = this.entry(id);
    if (entry && !this.owns(entry, owner)) return "owner";
    const sql = this.ctx.storage.sql;
    if (!entry?.draft && this.pendingCount() >= MAX_PENDING) return "full";
    const submitted = Math.max(Date.now(), (entry?.submitted ?? 0) + 1);
    sql.exec(
      `INSERT INTO entries (id, owner, draft, submitted) VALUES (?, ?, ?, ?)
       ON CONFLICT (id) DO UPDATE SET draft = excluded.draft, submitted = excluded.submitted, rejected = 0`,
      id, owner, draft, submitted,
    );
    return "ok";
  }

  status(id: string, owner: Uint8Array): { status: GalleryStatus; isListed: boolean } | null {
    const entry = this.entry(id);
    if (!entry || !this.owns(entry, owner)) return null;
    const status = entry.draft ? "pending" : entry.rejected ? "rejected" : "approved";
    return { status, isListed: entry.live !== null };
  }

  withdraw(id: string, owner: Uint8Array): boolean {
    const entry = this.entry(id);
    if (!entry || !this.owns(entry, owner)) return false;
    this.remove(id);
    return true;
  }

  list(query: string): GallerySummary[] {
    return this.ctx.storage.sql
      .exec<SummaryRow>(
        `SELECT id, name, event_date, maps, areas, updated FROM entries
         WHERE live IS NOT NULL AND instr(lower(name), lower(?)) > 0 ORDER BY event_date DESC, name LIMIT 500`,
        query,
      )
      .toArray()
      .map(({ event_date, ...row }) => ({ ...row, eventDate: event_date }));
  }

  map(id: string): string | null {
    return this.entry(id)?.live ?? null;
  }

  draft(id: string): string | null {
    return this.entry(id)?.draft ?? null;
  }

  report(id: string, reason: string): void {
    if (!this.entry(id)?.live) return;
    const sql = this.ctx.storage.sql;
    if (sql.exec<{ n: number }>("SELECT COUNT(*) AS n FROM reports WHERE id = ?", id).one().n >= MAX_REPORTS) return;
    sql.exec("INSERT INTO reports (id, reason, created) VALUES (?, ?, ?)", id, reason, Date.now());
  }

  pending(): { maps: PendingMap[]; total: number } {
    const sql = this.ctx.storage.sql;
    const maps = sql
      .exec<{ id: string; draft: string; submitted: number; live: number }>(
        `SELECT id, draft, submitted, live IS NOT NULL AS live FROM entries
         WHERE draft IS NOT NULL ORDER BY submitted LIMIT 10`,
      )
      .toArray()
      .map(({ live, ...row }) => ({ ...row, isUpdate: live === 1 }));
    return { maps, total: this.pendingCount() };
  }

  reports(): Report[] {
    return this.ctx.storage.sql
      .exec<Report & { [column: string]: SqlStorageValue }>(
        `SELECT reports.id, entries.name, reason, created FROM reports
         JOIN entries ON entries.id = reports.id ORDER BY created DESC LIMIT 100`,
      )
      .toArray();
  }

  private pendingCount(): number {
    return this.ctx.storage.sql.exec<{ n: number }>("SELECT COUNT(*) AS n FROM entries WHERE draft IS NOT NULL").one().n;
  }

  review(id: string, submitted: number, isApproved: boolean): boolean {
    const entry = this.entry(id);
    if (!entry?.draft || entry.submitted !== submitted) return false;
    const sql = this.ctx.storage.sql;
    if (!isApproved) {
      sql.exec("UPDATE entries SET draft = NULL, rejected = 1 WHERE id = ?", id);
      return true;
    }
    const map = JSON.parse(entry.draft) as GalleryMap;
    sql.exec(
      `UPDATE entries SET live = draft, draft = NULL, rejected = 0,
       name = ?, event_date = ?, maps = ?, areas = ?, updated = ? WHERE id = ?`,
      map.name, map.eventDate, map.maps.length, areaCount(map.maps), Date.now(), id,
    );
    return true;
  }

  dismissReports(id: string): void {
    this.ctx.storage.sql.exec("DELETE FROM reports WHERE id = ?", id);
  }

  remove(id: string): void {
    this.ctx.storage.sql.exec("DELETE FROM entries WHERE id = ?", id);
    this.dismissReports(id);
  }
}
