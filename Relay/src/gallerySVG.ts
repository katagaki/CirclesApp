import type { GalleryPage, GallerySpace } from "./galleryMap";
import { html, Markup } from "./html";

const COLORS = ["#ff944a", "#5b7cf0", "#00b54a", "#e8266b", "#00a5e8", "#9c529c", "#c7a126", "#2b8587"];

interface Box {
  x: number;
  y: number;
  width: number;
  height: number;
}

function box(space: GallerySpace, size: number): Box {
  return { x: space.x, y: space.y, width: space.width ?? size, height: space.height ?? size };
}

function bounds(boxes: Box[]): Box {
  let [left, top, right, bottom] = [Infinity, Infinity, -Infinity, -Infinity];
  for (const { x, y, width, height } of boxes) {
    left = Math.min(left, x);
    top = Math.min(top, y);
    right = Math.max(right, x + width);
    bottom = Math.max(bottom, y + height);
  }
  const margin = Math.max(right - left, bottom - top) * 0.03;
  return { x: left - margin, y: top - margin, width: right - left + margin * 2, height: bottom - top + margin * 2 };
}

function label(space: GallerySpace, area: Box, smallest: number): Markup | null {
  const code = space.number === 0 ? space.block : `${space.block}${String(space.number).padStart(2, "0")}`;
  const text = space.name ?? code;
  if (!text) return null;
  const units = [...text].reduce((sum, character) => sum + (character.charCodeAt(0) > 0x2e80 ? 1 : 0.62), 0);
  const isUpright = area.height > area.width * 1.5 && units > 2;
  const [along, across] = isUpright ? [area.height, area.width] : [area.width, area.height];
  const size = Math.min(across * 0.6, (along * 0.9) / units);
  if (size < smallest) return null;
  const [x, y] = [Math.round(area.x + area.width / 2), Math.round(area.y + area.height / 2)];
  const turn = isUpright ? html` transform="rotate(90 ${x} ${y})"` : null;
  return html`<text x="${x}" y="${y}" font-size="${size.toFixed(1)}"${turn}>${text}</text>`;
}

export function mapSVG(map: GalleryPage, showsLabels: boolean): string {
  const boxes = map.spaces.map((space) => box(space, map.spaceSize));
  const frame = bounds(boxes);
  const inset = map.spaceSize * 0.04;
  const paths = new Map<string, string>();
  const colors = new Map<number, string>();
  map.spaces.forEach((space, index) => {
    const color = colors.get(space.blockID) ?? COLORS[colors.size % COLORS.length];
    colors.set(space.blockID, color);
    const { x, y, width, height } = boxes[index];
    const [w, h] = [Math.max(width - inset * 2, 1), Math.max(height - inset * 2, 1)].map((side) => Number(side.toFixed(1)));
    const path = `M${(x + inset).toFixed(1)} ${(y + inset).toFixed(1)}h${w}v${h}h-${w}z`;
    paths.set(color, (paths.get(color) ?? "") + path);
  });
  const labels = showsLabels ? map.spaces.map((space, index) => label(space, boxes[index], frame.width / 500)) : null;
  return html`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${Math.round(frame.x)} ${Math.round(frame.y)} ${Math.round(frame.width)} ${Math.round(frame.height)}">
<style>path{fill-opacity:${showsLabels ? ".32" : ".75"};stroke-opacity:.9;stroke-width:${(map.spaceSize * 0.04).toFixed(1)}}text{cursor:default;-webkit-user-select:none;user-select:none;font-family:system-ui,sans-serif;font-weight:600;text-anchor:middle;dominant-baseline:central;fill:#1c1c1e}@media(prefers-color-scheme:dark){text{fill:#f2f2f7}}</style>
${[...paths].map(([color, path]) => html`<path fill="${color}" stroke="${color}" d="${path}"/>`)}
${labels}
</svg>`.value;
}
