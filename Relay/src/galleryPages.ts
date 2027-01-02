import { areaCount, type GalleryMap } from "./galleryMap";
import type { GallerySummary } from "./galleryStore";
import { GALLERY_STRINGS } from "./galleryStrings";
import { html, Markup } from "./html";
import { APP_STORE_ID } from "./landing";
import type { Language } from "./language";

const STYLE = `
:root {
  color-scheme: light dark;
  --background: light-dark(#f2f2f7, #000);
  --surface: light-dark(#fff, #1c1c1e);
  --control: light-dark(#e3e3e9, #2c2c2e);
  --separator: light-dark(#d8d8dc, #38383a);
  --label: light-dark(#000, #fff);
  --secondary: light-dark(#66666b, #a1a1a8);
  --tint: light-dark(#3b5bdb, #8ba5ff);
  --tint-fill: #4465e6;
  --destructive: light-dark(#d70015, #ff6961);
  --radius: 20px;
}
* { box-sizing: border-box; min-width: 0; }
body { margin: 0; font: 1.0625rem/1.45 system-ui, sans-serif; background: var(--background); color: var(--label); -webkit-text-size-adjust: 100%; }
header, main { max-width: 68rem; margin: 0 auto; padding-inline: max(1.25rem, env(safe-area-inset-left)) max(1.25rem, env(safe-area-inset-right)); }
header { padding-top: .5rem; }
header a { display: inline-flex; align-items: center; min-height: 44px; }
main { padding-block: 1rem 4rem; }
h1 { font-size: 2.125rem; line-height: 1.2; margin: 0 0 .25rem; overflow-wrap: anywhere; }
h2 { font-size: 1.375rem; line-height: 1.3; margin: 0 0 .75rem; }
h3 { font-size: 1.0625rem; line-height: 1.3; margin: 0; overflow-wrap: anywhere; }
p { margin: 0; text-wrap: pretty; }
:lang(ko) { word-break: keep-all; }
a { color: var(--tint); text-decoration: none; }
.secondary { color: var(--secondary); font-size: .9375rem; }
.map { display: block; width: 100%; background: var(--surface); border-radius: var(--radius); object-fit: contain; }
.search { position: relative; max-width: 32rem; margin-bottom: .75rem; }
.search svg { display: block; width: 1.125rem; height: 1.125rem; }
.search > svg { position: absolute; left: .9rem; top: 50%; translate: 0 -50%; color: var(--secondary); pointer-events: none; }
.search input { width: 100%; font: inherit; color: inherit; padding: .6rem 2.75rem; border: 0; border-radius: 999px; background: var(--control); -webkit-appearance: none; appearance: none; }
.search input::placeholder { color: var(--secondary); opacity: 1; }
.search input::-webkit-search-cancel-button { display: none; }
.search a { position: absolute; right: 0; top: 0; height: 100%; aspect-ratio: 1; display: grid; place-items: center; color: var(--secondary); }
.events { margin-top: 1.75rem; }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 18rem), 1fr)); gap: 1.75rem 1.25rem; }
.grid a { color: inherit; }
.grid .map { aspect-ratio: 4 / 3; padding: 1rem; margin-bottom: .6rem; }
.message { margin-top: 2.25rem; color: var(--secondary); }
.detail { display: grid; gap: 2.25rem; margin-top: 1.75rem; }
@media (min-width: 58rem) {
  .detail { grid-template-columns: minmax(0, 1fr) 21rem; }
  aside { order: 1; position: sticky; top: 1.5rem; align-self: start; }
}
.group { list-style: none; margin: 0; padding: 0 1.25rem; background: var(--surface); border-radius: var(--radius); }
.group > * { padding: 1rem 0; }
.group > * + * { border-top: 1px solid var(--separator); }
.steps { counter-reset: step; }
.steps > li { counter-increment: step; display: grid; grid-template-columns: 1.5rem minmax(0, 1fr); }
.steps > li::before { content: counter(step); color: var(--secondary); font-variant-numeric: tabular-nums; }
.steps > li:has(.button)::before { padding-top: .6rem; }
.steps .secondary { margin-top: .25rem; }
.steps .button + .secondary { margin-top: .6rem; }
.report { margin-top: .5rem; }
.report summary { padding-block: .7rem; }
.report form { margin-top: .75rem; }
textarea { display: block; width: 100%; font: inherit; color: inherit; padding: .75rem 1rem; margin-bottom: .75rem; border: 0; border-radius: var(--radius); background: var(--surface); resize: vertical; }
figure { margin: 0 0 2.25rem; }
figcaption { margin-bottom: .75rem; }
figcaption h2 { margin: 0; }
figure .map { max-height: 80vh; padding: 1rem; }
.button, button { display: inline-block; font: inherit; font-weight: 600; text-align: center; border: 0; border-radius: 999px; padding: .6rem 1.25rem; background: var(--tint-fill); color: #fff; }
.button { display: block; }
button:active { opacity: .7; }
button.plain { background: var(--control); color: var(--label); }
button.destructive { background: var(--control); color: var(--destructive); }
:focus-visible { outline: 3px solid var(--tint); outline-offset: 2px; }
`;

const GALLERY_STYLE = `
* { cursor: default; -webkit-user-select: none; user-select: none; }
input, textarea { cursor: text; -webkit-user-select: text; user-select: text; }
a, img { -webkit-touch-callout: none; -webkit-user-drag: none; }
a, button, summary { -webkit-tap-highlight-color: transparent; }
a:active, summary:active { opacity: .7; }
@media (hover: hover) {
  a:hover .map { box-shadow: inset 0 0 0 2px var(--separator); }
  .button:hover, button:hover { filter: brightness(.92); }
}
`;

const SEARCH_ICON = new Markup(`<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><circle cx="9" cy="9" r="5.5"/><path d="M13.2 13.2 17 17"/></svg>`);
const CLEAR_ICON = new Markup(`<svg viewBox="0 0 20 20" aria-hidden="true"><circle cx="10" cy="10" r="8" fill="currentColor"/><path d="m7.4 7.4 5.2 5.2m0-5.2-5.2 5.2" stroke="var(--control)" stroke-width="1.6" stroke-linecap="round"/></svg>`);

export function respond(
  lang: Language,
  title: string,
  header: Markup | null,
  body: Markup,
  options: { status?: number; isPrivate?: boolean; style?: string; listingID?: string } = {},
): Response {
  const nonce = crypto.randomUUID();
  const argument = options.listingID ? `, app-argument=https://circles.ktgk.app/gallery/${options.listingID}` : "";
  const page = html`<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
${!options.isPrivate && html`<meta name="apple-itunes-app" content="app-id=${APP_STORE_ID}${argument}">`}
<meta property="og:site_name" content="CiRCLES">
<meta property="og:title" content="${title}">
<title>${title}</title>
<style nonce="${nonce}">${new Markup(STYLE + (options.isPrivate ? "" : GALLERY_STYLE) + (options.style ?? ""))}</style>
</head>
<body>
${header && html`<header>${header}</header>`}
<main aria-label="${title}">${body}</main>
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

function date(day: string, lang: Language): string {
  return new Intl.DateTimeFormat(lang, { dateStyle: "long", timeZone: "UTC" }).format(new Date(`${day}T00:00:00Z`));
}

function backLink(lang: Language): Markup {
  return html`<a href="/gallery">‹ ${GALLERY_STRINGS[lang].title}</a>`;
}

export function listPage(lang: Language, entries: GallerySummary[], query: string): Response {
  const text = GALLERY_STRINGS[lang];
  const today = new Date(Date.now() + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
  const upcoming = entries.filter((entry) => entry.eventDate >= today).reverse();
  const past = entries.filter((entry) => entry.eventDate < today);
  const section = (title: string, items: GallerySummary[]) =>
    items.length > 0 && html`<section class="events">
<h2>${title}</h2>
<div class="grid">${items.map((entry) => html`<a href="/gallery/${entry.id}" draggable="false">
<img class="map" src="/gallery/${entry.id}/preview.svg?v=${entry.updated}" alt="" loading="lazy" draggable="false">
<h3>${entry.name}</h3>
<p class="secondary">${date(entry.eventDate, lang)}</p>
<p class="secondary">${text.maps(entry.maps)} · ${text.areas(entry.areas)}</p>
</a>`)}</div>
</section>`;
  return respond(lang, text.title, null, html`<form class="search" action="/gallery" role="search">
${SEARCH_ICON}
<input type="search" name="q" value="${query}" placeholder="${text.search}" aria-label="${text.search}" maxlength="100">
${query !== "" && html`<a href="/gallery" aria-label="${text.clear}">${CLEAR_ICON}</a>`}
</form>
<p class="secondary">${text.intro}</p>
${section(text.upcoming, upcoming)}
${section(text.past, past)}
${entries.length === 0 && html`<p class="message">${query ? text.noResults : text.empty}</p>`}`);
}

export function detailPage(lang: Language, id: string, map: GalleryMap, isReported: boolean): Response {
  const text = GALLERY_STRINGS[lang];
  const days = new Map(map.days.map((day) => [day.id, day.label]));
  const facts = [date(map.eventDate, lang), text.maps(map.maps.length), text.areas(areaCount(map.maps))];
  return respond(lang, map.name, backLink(lang), html`<h1>${map.name}</h1>
<p class="secondary">${facts.join(" · ")}</p>
<div class="detail">
<aside>
<h2>${text.useTitle}</h2>
<ol class="group steps">
<li><div>
<a href="${map.source}" rel="noopener nofollow ugc">${text.official}</a>
<p class="secondary">${text.officialNote}</p>
</div></li>
<li><div>
<a class="button" href="circles-app://gallery?i=${id}">${text.open}</a>
<p class="secondary">${text.openNote}</p>
</div></li>
</ol>
${isReported
    ? html`<p class="report secondary" role="status">${text.reported}</p>`
    : html`<details class="report"><summary class="secondary">${text.report}</summary>
<form method="post" action="/gallery/${id}/report">
<textarea name="reason" rows="3" maxlength="500" required aria-label="${text.reportNote}" placeholder="${text.reportNote}"></textarea>
<button class="plain">${text.send}</button>
</form></details>`}
</aside>
<div>${map.maps.map((page) => {
    const day = map.days.length > 1 && days.get(page.dayID);
    const about = [day, map.maps.length > 1 && text.areas(page.spaces.length)].filter(Boolean).join(" · ");
    const image = `/gallery/${id}/${page.id}.svg?v=${map.revision}`;
    return html`<figure>
<figcaption><h2>${page.name}</h2>${about !== "" && html`<p class="secondary">${about}</p>`}</figcaption>
<a href="${image}" draggable="false"><img class="map" src="${image}" alt="${page.name}" draggable="false"></a>
</figure>`;
  })}</div>
</div>`, { listingID: id });
}

export function missingPage(lang: Language): Response {
  const text = GALLERY_STRINGS[lang];
  return respond(lang, text.title, backLink(lang), html`<h1>${text.missing}</h1>
<p class="secondary">${text.missingNote}</p>`, { status: 404 });
}
