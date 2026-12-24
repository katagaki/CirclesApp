import { areaCount, type GalleryMap } from "./galleryMap";
import type { GallerySummary } from "./galleryStore";
import { GALLERY_STRINGS } from "./galleryStrings";
import { html, Markup } from "./html";
import { APP_STORE } from "./landing";
import type { Language } from "./language";

const STYLE = `
:root {
  color-scheme: light dark;
  --bg: light-dark(#f2f2f7, #000);
  --card: light-dark(#fff, #1c1c1e);
  --well: light-dark(#f5f6fa, #242428);
  --chrome: light-dark(rgb(242 242 247 / .78), rgb(18 18 20 / .78));
  --pill: light-dark(rgb(118 118 128 / .12), rgb(118 118 128 / .24));
  --pill-hover: light-dark(rgb(118 118 128 / .18), rgb(118 118 128 / .34));
  --line: light-dark(rgb(60 60 67 / .12), rgb(255 255 255 / .12));
  --line-subtle: light-dark(rgb(60 60 67 / .07), rgb(255 255 255 / .08));
  --label: light-dark(#1c1c1e, #f5f5f7);
  --dim: light-dark(rgb(60 60 67 / .68), rgb(235 235 245 / .64));
  --dimmer: light-dark(rgb(60 60 67 / .45), rgb(235 235 245 / .42));
  --accent: light-dark(#5c7cff, #8ba5ff);
  --accent-text: light-dark(#3b5bdb, #8ba5ff);
  --accent-fill: light-dark(#4e6ef2, #5c7cff);
  --accent-soft: light-dark(rgb(92 124 255 / .12), rgb(139 165 255 / .18));
  --accent-soft-hover: light-dark(rgb(92 124 255 / .19), rgb(139 165 255 / .26));
  --danger: light-dark(#ff3b30, #ff453a);
  --danger-soft: light-dark(rgb(255 59 48 / .12), rgb(255 69 58 / .18));
  --warn-text: light-dark(#b25000, #ff9f0a);
  --warn-soft: light-dark(rgb(255 149 0 / .14), rgb(255 159 10 / .2));
  --success: light-dark(#248a3d, #30d158);
  --success-soft: light-dark(rgb(52 199 89 / .14), rgb(48 209 88 / .18));
  --shadow: light-dark(0 1px 2px rgb(0 0 0 / .04), none);
  --shadow-card: light-dark(0 1px 2px rgb(0 0 0 / .04), none), light-dark(0 6px 20px rgb(0 0 0 / .04), none);
  --shadow-lift: light-dark(0 10px 28px rgb(0 0 0 / .09), 0 10px 28px rgb(0 0 0 / .45));
  --radius-card: 22px;
  --radius-well: 14px;
}
@supports (color: color(display-p3 0 0 0)) {
  :root {
    --accent: light-dark(color(display-p3 0.361 0.488 1), color(display-p3 0.544 0.647 1));
    --accent-text: light-dark(color(display-p3 0.27 0.40 0.94), color(display-p3 0.544 0.647 1));
    --accent-fill: light-dark(color(display-p3 0.34 0.46 0.98), color(display-p3 0.38 0.50 1));
  }
}
* { box-sizing: border-box; min-width: 0; }
html { -webkit-text-size-adjust: 100%; }
body {
  margin: 0;
  font: 16px/1.5 -apple-system, BlinkMacSystemFont, "SF Pro Text", "Hiragino Sans", "Noto Sans JP", system-ui, sans-serif;
  background: var(--bg);
  color: var(--label);
  -webkit-font-smoothing: antialiased;
}
.bar {
  position: sticky;
  top: 0;
  z-index: 20;
  background: var(--chrome);
  -webkit-backdrop-filter: saturate(180%) blur(20px);
  backdrop-filter: saturate(180%) blur(20px);
  border-bottom: 1px solid var(--line-subtle);
}
.bar-inner {
  max-width: 68rem;
  margin: 0 auto;
  padding: .75rem max(1.25rem, env(safe-area-inset-left));
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
}
.brand {
  display: inline-flex;
  align-items: center;
  gap: .6rem;
  color: inherit;
  text-decoration: none;
  font-weight: 700;
  font-size: 1rem;
  letter-spacing: -.015em;
}
.brand-mark {
  width: 28px;
  height: 28px;
  border-radius: 7px;
  background: linear-gradient(180deg, #94d3fe, #738eef);
  display: grid;
  place-items: center;
  box-shadow: inset 0 1px 0 rgb(255 255 255 / .4), 0 1px 3px rgb(78 110 242 / .25);
  flex: none;
}
.brand-mark svg { width: 18px; height: 18px; display: block; }
.bar-group {
  display: inline-flex;
  align-items: center;
  gap: .55rem;
  min-width: 0;
}
.nav-pill {
  display: inline-flex;
  align-items: center;
  gap: .35rem;
  padding: .42rem .9rem;
  border-radius: 999px;
  background: var(--card);
  border: 1px solid var(--line-subtle);
  box-shadow: var(--shadow);
  color: var(--label);
  font-size: .88rem;
  font-weight: 600;
  text-decoration: none;
  white-space: nowrap;
  max-width: 100%;
  overflow: hidden;
  text-overflow: ellipsis;
  transition: background-color .15s ease, transform .12s ease;
}
@media (max-width: 30rem) {
  .nav-pill { font-size: .8rem; padding: .38rem .75rem; }
}
.nav-pill:hover { background: var(--pill); }
.nav-pill:active { transform: scale(.97); }
.nav-pill svg { width: 15px; height: 15px; flex: none; }
.nav-pill.accent { background: var(--accent-soft); border-color: transparent; box-shadow: none; color: var(--accent-text); }
.nav-pill.accent:hover { background: var(--accent-soft-hover); }
main {
  max-width: 68rem;
  margin: 0 auto;
  padding: 2rem max(1.25rem, env(safe-area-inset-left)) 4.5rem;
}
.hero { max-width: 44rem; }
h1 {
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Hiragino Sans", system-ui, sans-serif;
  font-size: clamp(1.9rem, 5vw, 2.65rem);
  font-weight: 700;
  letter-spacing: -.028em;
  line-height: 1.12;
  margin: 0 0 .5rem;
  text-wrap: balance;
  overflow-wrap: anywhere;
}
h2 {
  font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "Hiragino Sans", system-ui, sans-serif;
  font-size: 1.25rem;
  font-weight: 700;
  letter-spacing: -.02em;
  margin: 0;
}
h3 {
  font-size: 1.05rem;
  font-weight: 600;
  letter-spacing: -.012em;
  line-height: 1.3;
  margin: 0;
  overflow-wrap: anywhere;
}
p { margin: 0; text-wrap: pretty; }
a { color: var(--accent-text); }
.lead { color: var(--dim); font-size: 1.02rem; line-height: 1.5; }
.dim { color: var(--dim); font-size: .92rem; }
.num { font-variant-numeric: tabular-nums; }
.search {
  position: relative;
  margin: 1.5rem 0 0;
  max-width: 34rem;
}
.search-icon {
  position: absolute;
  left: 1rem;
  top: 50%;
  transform: translateY(-50%);
  width: 18px;
  height: 18px;
  color: var(--dimmer);
  pointer-events: none;
}
.search input {
  width: 100%;
  font: inherit;
  color: inherit;
  padding: .75rem 2.75rem .75rem 2.75rem;
  border: 1px solid var(--line-subtle);
  border-radius: 999px;
  background: var(--card);
  box-shadow: var(--shadow);
  appearance: none;
  -webkit-appearance: none;
  transition: border-color .15s ease, box-shadow .15s ease;
}
.search input::placeholder { color: var(--dimmer); }
.search input::-webkit-search-cancel-button { -webkit-appearance: none; }
.search input:focus { outline: none; border-color: var(--accent); box-shadow: 0 0 0 4px var(--accent-soft); }
.search-clear {
  position: absolute;
  right: .55rem;
  top: 50%;
  transform: translateY(-50%);
  width: 28px;
  height: 28px;
  border-radius: 999px;
  background: var(--pill);
  color: var(--dim);
  display: grid;
  place-items: center;
  text-decoration: none;
}
.search-clear:hover { background: var(--pill-hover); color: var(--label); }
.search-clear svg { width: 14px; height: 14px; }
textarea {
  font: inherit;
  color: inherit;
  width: 100%;
  padding: .75rem .95rem;
  border: 1px solid var(--line);
  border-radius: 14px;
  background: var(--well);
  resize: vertical;
}
textarea:focus { outline: none; border-color: var(--accent); box-shadow: 0 0 0 3px var(--accent-soft); }
.section-head {
  display: flex;
  align-items: center;
  gap: .55rem;
  margin: 2.25rem 0 1rem;
}
.badge {
  display: inline-flex;
  align-items: center;
  gap: .3rem;
  padding: .18rem .6rem;
  border-radius: 999px;
  background: var(--pill);
  color: var(--dim);
  font-size: .8rem;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}
.badge.accent { background: var(--accent-soft); color: var(--accent-text); }
.badge.warn { background: var(--warn-soft); color: var(--warn-text); }
.badge.danger { background: var(--danger-soft); color: var(--danger); }
.badge.success { background: var(--success-soft); color: var(--success); }
.grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 18.5rem), 1fr));
  gap: 1.25rem;
}
.card {
  display: flex;
  flex-direction: column;
  background: var(--card);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-card);
  box-shadow: var(--shadow-card);
  color: inherit;
  text-decoration: none;
  overflow: hidden;
  transition: transform .18s ease, box-shadow .18s ease, border-color .18s ease;
}
a.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--shadow-lift);
  border-color: var(--line);
}
a.card:active { transform: translateY(0) scale(.99); }
.card-well {
  padding: 10px 10px 0;
}
.card-well .map {
  aspect-ratio: 4 / 3;
  object-fit: contain;
  padding: .75rem;
  border-radius: var(--radius-well);
}
.card-body {
  padding: .9rem 1.05rem 1.05rem;
  display: flex;
  flex-direction: column;
  gap: .35rem;
  flex: 1;
}
.card-meta {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: .4rem;
  margin-top: .25rem;
}
.map {
  display: block;
  width: 100%;
  background: var(--well);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-well);
}
.meta-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: .45rem;
  margin-top: .65rem;
}
.detail {
  display: grid;
  gap: 1.5rem;
  grid-template-columns: minmax(0, 1fr);
  margin-top: 1.75rem;
}
@media (min-width: 58rem) {
  .detail { grid-template-columns: minmax(0, 1fr) 21.5rem; gap: 2rem; }
  aside { position: sticky; top: 4.75rem; align-self: start; order: 2; }
}
.panel {
  background: var(--card);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-card);
  box-shadow: var(--shadow-card);
  padding: 1.35rem;
}
.panel + .panel { margin-top: 1rem; }
.panel h2 { font-size: 1.12rem; margin-bottom: 1.1rem; }
.steps {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 1.15rem;
}
.step {
  display: grid;
  grid-template-columns: 28px minmax(0, 1fr);
  gap: .8rem;
  align-items: start;
}
.step-num {
  width: 28px;
  height: 28px;
  border-radius: 999px;
  background: var(--accent-soft);
  color: var(--accent-text);
  font-family: "SF Pro Rounded", ui-rounded, -apple-system, system-ui, sans-serif;
  font-size: .88rem;
  font-weight: 700;
  display: grid;
  place-items: center;
  margin-top: .5rem;
}
.step-body .dim { margin-top: .45rem; font-size: .88rem; line-height: 1.45; }
.divider {
  height: 1px;
  background: var(--line-subtle);
  margin: 1.25rem 0 1rem;
}
.store-link {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: .5rem;
  padding: .5rem .65rem;
  margin: 0 -.65rem;
  border-radius: 12px;
  font-size: .92rem;
  font-weight: 600;
  text-decoration: none;
  color: var(--accent-text);
  transition: background-color .15s ease;
}
.store-link:hover { background: var(--accent-soft); }
.store-link svg { width: 15px; height: 15px; flex: none; opacity: .75; }
.map-card {
  margin: 0 0 1.25rem;
  background: var(--card);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-card);
  box-shadow: var(--shadow-card);
  padding: 1rem;
}
.map-card:last-child { margin-bottom: 0; }
.map-card figcaption {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: .5rem;
  padding: .1rem .25rem .85rem;
}
.map-card .map {
  max-height: 76vh;
  object-fit: contain;
  padding: .6rem;
}
.map-link { display: block; border-radius: var(--radius-well); }
.button, button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: .45rem;
  font: inherit;
  font-size: .95rem;
  font-weight: 600;
  border: 0;
  border-radius: 999px;
  padding: .68rem 1.25rem;
  background: var(--accent-fill);
  color: #fff;
  text-decoration: none;
  cursor: pointer;
  box-shadow: inset 0 1px 0 rgb(255 255 255 / .22), 0 2px 10px rgb(78 110 242 / .26);
  transition: filter .15s ease, transform .12s ease, background-color .15s ease;
}
.button:hover, button:hover { filter: brightness(1.06); }
.button:active, button:active { transform: scale(.98); }
.button.full, button.full { width: 100%; }
.button.tinted, button.tinted {
  background: var(--accent-soft);
  color: var(--accent-text);
  box-shadow: none;
}
.button.tinted:hover, button.tinted:hover { background: var(--accent-soft-hover); filter: none; }
button.quiet, .button.quiet {
  background: var(--pill);
  color: var(--label);
  box-shadow: none;
}
button.quiet:hover, .button.quiet:hover { background: var(--pill-hover); filter: none; }
button.danger, .button.danger {
  background: var(--danger);
  color: #fff;
  box-shadow: inset 0 1px 0 rgb(255 255 255 / .22), 0 2px 10px rgb(255 59 48 / .24);
}
.button svg, button svg { width: 16px; height: 16px; flex: none; }
.report-panel { padding: .95rem 1.25rem; }
.report-panel summary {
  cursor: pointer;
  color: var(--dim);
  font-size: .92rem;
  font-weight: 500;
  list-style: none;
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.report-panel summary::-webkit-details-marker { display: none; }
.report-panel summary::after { content: "›"; font-size: 1.15rem; color: var(--dimmer); transition: transform .15s ease; }
.report-panel[open] summary::after { transform: rotate(90deg); }
.report-panel form { margin-top: .85rem; display: flex; flex-direction: column; gap: .75rem; }
.notice {
  display: flex;
  align-items: center;
  gap: .55rem;
  padding: .85rem 1.05rem;
  border-radius: 16px;
  background: var(--success-soft);
  color: var(--success);
  font-size: .92rem;
  font-weight: 600;
}
.notice svg { width: 18px; height: 18px; flex: none; }
.empty {
  margin-top: 2rem;
  background: var(--card);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-card);
  box-shadow: var(--shadow-card);
  padding: 3rem 1.5rem;
  text-align: center;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: .75rem;
}
.empty-icon {
  width: 52px;
  height: 52px;
  border-radius: 999px;
  background: var(--accent-soft);
  color: var(--accent-text);
  display: grid;
  place-items: center;
  margin-bottom: .25rem;
}
.empty-icon svg { width: 24px; height: 24px; }
.empty p { color: var(--dim); max-width: 28rem; }
.stack { display: flex; flex-direction: column; gap: 1.25rem; }
.admin-card {
  background: var(--card);
  border: 1px solid var(--line-subtle);
  border-radius: var(--radius-card);
  box-shadow: var(--shadow-card);
  padding: 1.35rem;
}
.admin-head {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: .5rem .65rem;
  margin-bottom: .5rem;
}
.admin-head h3 { font-size: 1.15rem; }
.admin-head a { color: var(--accent-text); text-decoration: none; }
.admin-head a:hover { text-decoration: underline; }
.admin-url {
  display: inline-block;
  margin-top: .45rem;
  font-size: .9rem;
  overflow-wrap: anywhere;
}
.quote {
  margin: .75rem 0;
  padding: .75rem .95rem;
  border-radius: 12px;
  background: var(--well);
  border: 1px solid var(--line-subtle);
}
.row { display: flex; flex-wrap: wrap; gap: .65rem; margin: 1rem 0 0; }
.admin-maps { display: grid; gap: 1rem; margin-top: 1.15rem; }
.admin-maps figure { margin: 0; }
.admin-maps figcaption { font-size: .92rem; font-weight: 600; color: var(--dim); margin-bottom: .45rem; }
.admin-maps .map { max-height: 70vh; object-fit: contain; padding: .5rem; }
.words {
  margin-top: 1rem;
  padding: .75rem .9rem;
  border-radius: 12px;
  background: var(--well);
  border: 1px solid var(--line-subtle);
  color: var(--dim);
  font-size: .85rem;
  line-height: 1.5;
  max-height: 12rem;
  overflow: auto;
  overflow-wrap: anywhere;
}
:focus-visible { outline: 3px solid var(--accent); outline-offset: 2px; }
`;

const BRAND_ICON = new Markup(`<span class="brand-mark" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none"><rect x="3.5" y="4.5" width="7" height="6" rx="1.6" fill="#fff" fill-opacity=".95"/><rect x="13.5" y="4.5" width="7" height="10" rx="1.6" fill="#fff" fill-opacity=".75"/><rect x="3.5" y="13.5" width="7" height="6" rx="1.6" fill="#fff" fill-opacity=".75"/><rect x="13.5" y="17.5" width="7" height="2" rx="1" fill="#fff" fill-opacity=".95"/></svg></span>`);
const SEARCH_ICON = new Markup(`<svg class="search-icon" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="9" r="5.5"/><path d="M13.2 13.2L17 17"/></svg>`);
const CLOSE_ICON = new Markup(`<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7"/></svg>`);
const BACK_ICON = new Markup(`<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 3.5L5.5 8 10 12.5"/></svg>`);
const EXTERNAL_ICON = new Markup(`<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 3.5h6.5V10M12.5 3.5L5.5 10.5"/></svg>`);
const CHEVRON_ICON = new Markup(`<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 3.5L10.5 8 6 12.5"/></svg>`);
const CHECK_ICON = new Markup(`<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="10" cy="10" r="8"/><path d="M6.8 10.2l2.1 2.1 4.4-4.6"/></svg>`);
const MAP_ICON = new Markup(`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 4L3.5 6.5v13L9 17l6 2.5 5.5-2.5v-13L15 6.5 9 4z"/><path d="M9 4v13M15 6.5v13"/></svg>`);

export function respond(
  lang: Language,
  title: string,
  body: Markup,
  options: { status?: number; isPrivate?: boolean; header?: Markup } = {},
): Response {
  const nonce = crypto.randomUUID();
  const page = html`<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta property="og:site_name" content="CiRCLES">
<meta property="og:title" content="${title}">
<title>${title}</title>
<style nonce="${nonce}">${new Markup(STYLE)}</style>
</head>
<body>
${options.header ?? null}
<main>${body}</main>
</body>
</html>`;
  return new Response(page.value, {
    status: options.status ?? 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Content-Security-Policy": `default-src 'none'; style-src 'nonce-${nonce}'; img-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'`,
      "Referrer-Policy": options.isPrivate ? "same-origin" : "strict-origin-when-cross-origin",
      "Cache-Control": options.isPrivate || options.status ? "no-store" : "public, max-age=60",
      Vary: "Accept-Language",
    },
  });
}

export function topBar(left: Markup, right: Markup | null = null): Markup {
  return html`<header class="bar"><div class="bar-inner">${left}${right}</div></header>`;
}

export function brandLink(href = "/gallery", label = "CiRCLES"): Markup {
  return html`<a class="brand" href="${href}">${BRAND_ICON}<span>${label}</span></a>`;
}

function date(day: string, lang: Language): string {
  return new Intl.DateTimeFormat(lang, { dateStyle: "long", timeZone: "UTC" }).format(new Date(`${day}T00:00:00Z`));
}

export function listPage(lang: Language, entries: GallerySummary[], query: string): Response {
  const text = GALLERY_STRINGS[lang];
  const today = new Date(Date.now() + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
  const upcoming = entries.filter((entry) => entry.eventDate >= today).reverse();
  const past = entries.filter((entry) => entry.eventDate < today);
  const section = (title: string, items: GallerySummary[]) =>
    items.length > 0 && html`<div class="section-head"><h2>${title}</h2><span class="badge">${items.length}</span></div>
<div class="grid">${items.map((entry) => html`<a class="card" href="/gallery/${entry.id}">
<div class="card-well"><img class="map" src="/gallery/${entry.id}/preview.svg?v=${entry.updated}" alt="" loading="lazy"></div>
<div class="card-body">
<h3>${entry.name}</h3>
<p class="dim num">${date(entry.eventDate, lang)}</p>
<div class="card-meta"><span class="badge">${text.maps(entry.maps)}</span><span class="badge">${text.areas(entry.areas)}</span></div>
</div>
</a>`)}</div>`;
  const header = topBar(brandLink(), html`<a class="nav-pill accent" href="${APP_STORE}">${text.get}</a>`);
  return respond(lang, text.title, html`<div class="hero">
<h1>${text.title}</h1>
<p class="lead">${text.intro}</p>
<form class="search" action="/gallery" role="search">
${SEARCH_ICON}
<input type="search" name="q" value="${query}" placeholder="${text.search}" aria-label="${text.search}" maxlength="100">
${query !== "" && html`<a class="search-clear" href="/gallery" aria-label="${text.clear}">${CLOSE_ICON}</a>`}
</form>
</div>
${section(text.upcoming, upcoming)}
${section(text.past, past)}
${entries.length === 0 && html`<div class="empty">
<div class="empty-icon">${MAP_ICON}</div>
<h2>${query ? text.noResults : text.empty}</h2>
${query !== "" && html`<a class="button tinted" href="/gallery">${text.clear}</a>`}
</div>`}`, { header });
}

export function detailPage(lang: Language, id: string, map: GalleryMap, isReported: boolean): Response {
  const text = GALLERY_STRINGS[lang];
  const days = new Map(map.days.map((day) => [day.id, day.label]));
  const header = topBar(
    html`<a class="nav-pill" href="/gallery">${BACK_ICON}<span>${text.title}</span></a>`,
    brandLink(),
  );
  return respond(lang, map.name, html`<div class="hero">
<h1>${map.name}</h1>
<div class="meta-row">
<span class="badge">${date(map.eventDate, lang)}</span>
<span class="badge">${text.maps(map.maps.length)}</span>
<span class="badge">${text.areas(areaCount(map.maps))}</span>
</div>
</div>
<div class="detail">
<aside>
<div class="panel">
<h2>${text.useTitle}</h2>
<ol class="steps">
<li class="step">
<span class="step-num" aria-hidden="true">1</span>
<div class="step-body">
<a class="button tinted full" href="${map.source}" rel="noopener nofollow ugc"><span>${text.official}</span>${EXTERNAL_ICON}</a>
<p class="dim">${text.officialNote}</p>
</div>
</li>
<li class="step">
<span class="step-num" aria-hidden="true">2</span>
<div class="step-body">
<a class="button full" href="circles-app://gallery?i=${id}">${text.open}</a>
<p class="dim">${text.openNote}</p>
</div>
</li>
</ol>
<div class="divider"></div>
<a class="store-link" href="${APP_STORE}"><span>${text.get}</span>${CHEVRON_ICON}</a>
</div>
${isReported
    ? html`<div class="panel"><div class="notice">${CHECK_ICON}<span>${text.reported}</span></div></div>`
    : html`<details class="panel report-panel"><summary>${text.report}</summary>
<form method="post" action="/gallery/${id}/report">
<textarea name="reason" rows="3" maxlength="500" required aria-label="${text.reportNote}" placeholder="${text.reportNote}"></textarea>
<button class="quiet">${text.send}</button>
</form></details>`}
</aside>
<section>${map.maps.map((page) => {
    const day = days.get(page.dayID);
    return html`<figure class="map-card">
<figcaption>
<h3>${page.name}</h3>
<div class="card-meta">${day ? html`<span class="badge accent">${day}</span>` : null}<span class="badge">${text.areas(page.spaces.length)}</span></div>
</figcaption>
<a class="map-link" href="/gallery/${id}/${page.id}.svg?v=${map.revision}"><img class="map" src="/gallery/${id}/${page.id}.svg?v=${map.revision}" alt="${page.name}"></a>
</figure>`;
  })}</section>
</div>`, { header });
}

export function missingPage(lang: Language): Response {
  const text = GALLERY_STRINGS[lang];
  const header = topBar(brandLink());
  return respond(lang, text.title, html`<div class="empty">
<div class="empty-icon">${MAP_ICON}</div>
<h1>${text.missing}</h1>
<a class="button" href="/gallery">${text.title}</a>
</div>`, { status: 404, header });
}
