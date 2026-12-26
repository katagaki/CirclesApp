export const MAX_GALLERY_BYTES = 1024 * 1024;

const MAX_ID = 10_000_000;
const MAX_SIDE = 8192;
const MAX_MAPS = 48;
const MAX_SPACES = 10_000;
const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;
const DAY = /^\d{4}-\d{2}-\d{2}$/;
const FINGERPRINT = /^[A-Za-z0-9_-]{342}$/;

export interface GallerySpace {
  blockID: number;
  block: string;
  number: number;
  name?: string;
  x: number;
  y: number;
  width?: number;
  height?: number;
  layout: number;
}

export interface GalleryPage {
  id: number;
  dayID: number;
  name: string;
  image: string;
  width: number;
  height: number;
  spaceSize: number;
  supportsSubspaces: boolean;
  fingerprint: string;
  spaces: GallerySpace[];
}

export interface GalleryMap {
  version: number;
  id: string;
  revision: number;
  name: string;
  eventDate: string;
  source: string;
  days: { id: number; label: string; date: string }[];
  maps: GalleryPage[];
  circles: never[];
}

class Invalid extends Error {}

type Fields = { [key: string]: unknown };

function fields(value: unknown): Fields {
  if (!value || typeof value !== "object" || Array.isArray(value)) throw new Invalid("object expected");
  return value as Fields;
}

function list(value: unknown, max: number): unknown[] {
  if (!Array.isArray(value) || value.length === 0 || value.length > max) throw new Invalid("bad list");
  return value;
}

function int(value: unknown, min: number, max: number): number {
  if (!Number.isSafeInteger(value) || (value as number) < min || (value as number) > max) throw new Invalid("bad number");
  return value as number;
}

function text(value: unknown, max = 200): string {
  if (typeof value !== "string" || value.length > max) throw new Invalid("bad text");
  return value.replace(/[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, " ").trim();
}

function required(value: unknown): string {
  const result = text(value);
  if (!result) throw new Invalid("text required");
  return result;
}

function matching(value: unknown, pattern: RegExp): string {
  if (typeof value !== "string" || !pattern.test(value)) throw new Invalid("bad value");
  return value;
}

function day(value: unknown): string {
  const result = matching(value, DAY);
  const time = Date.parse(`${result}T00:00:00Z`);
  if (Number.isNaN(time) || new Date(time).toISOString().slice(0, 10) !== result) throw new Invalid("bad date");
  return result;
}

function webAddress(value: unknown): string {
  const url = URL.parse(text(value, 1000));
  if (!url || (url.protocol !== "https:" && url.protocol !== "http:") || url.username || url.password) {
    throw new Invalid("bad address");
  }
  return url.href;
}

function space(value: unknown, width: number, height: number): GallerySpace {
  const raw = fields(value);
  const name = raw.name === undefined ? "" : text(raw.name);
  return {
    blockID: int(raw.blockID, 1, MAX_ID),
    block: text(raw.block),
    number: int(raw.number, 0, MAX_ID),
    ...(name ? { name } : {}),
    x: int(raw.x, -MAX_SIDE, width),
    y: int(raw.y, -MAX_SIDE, height),
    ...(raw.width === undefined ? {} : { width: int(raw.width, 1, MAX_SIDE) }),
    ...(raw.height === undefined ? {} : { height: int(raw.height, 1, MAX_SIDE) }),
    layout: int(raw.layout, -1, 100),
  };
}

function page(value: unknown): GalleryPage {
  const raw = fields(value);
  const width = int(raw.width, 1, MAX_SIDE);
  const height = int(raw.height, 1, MAX_SIDE);
  return {
    id: int(raw.id, 1, MAX_ID),
    dayID: int(raw.dayID, 1, MAX_ID),
    name: text(raw.name),
    image: "",
    width,
    height,
    spaceSize: int(raw.spaceSize, 1, MAX_SIDE),
    supportsSubspaces: raw.supportsSubspaces === true,
    fingerprint: matching(raw.fingerprint, FINGERPRINT),
    spaces: list(raw.spaces, MAX_SPACES).map((item) => space(item, width, height)),
  };
}

/** Rebuilds the map from known fields only, so images, circles and notes can never be published. */
export function readGalleryMap(json: string): GalleryMap | null {
  try {
    const raw = fields(JSON.parse(json));
    const maps = list(raw.maps, MAX_MAPS).map(page);
    if (new Set(maps.map((map) => map.id)).size !== maps.length) return null;
    if (areaCount(maps) > MAX_SPACES) return null;
    return {
      version: int(raw.version, 1, 1),
      id: matching(raw.id, UUID),
      revision: int(raw.revision, 1, MAX_ID),
      name: required(raw.name),
      eventDate: day(raw.eventDate),
      source: webAddress(raw.source),
      days: list(raw.days, 60).map((item) => {
        const value = fields(item);
        return { id: int(value.id, 1, MAX_ID), label: text(value.label), date: day(value.date) };
      }),
      maps,
      circles: [],
    };
  } catch (error) {
    if (error instanceof Invalid || error instanceof SyntaxError) return null;
    throw error;
  }
}

export function areaCount(maps: GalleryPage[]): number {
  return maps.reduce((sum, map) => sum + map.spaces.length, 0);
}
