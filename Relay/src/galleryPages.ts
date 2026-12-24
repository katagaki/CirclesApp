import { areaCount, type GalleryMap } from "./galleryMap";
import type { GallerySummary } from "./galleryStore";
import { GALLERY_STRINGS } from "./galleryStrings";
import { html, Markup } from "./html";
import { APP_STORE } from "./landing";
import type { Language } from "./language";

const STYLE = `
:root { color-scheme: light dark; --tint: light-dark(#4763d8, #8fa6ff); --fill: #4763d8; --line: light-dark(#0001, #fff2); --well: light-dark(#f4f5f9, #17181d); --dim: light-dark(#5c5e66, #a3a5ae); }
* { box-sizing: border-box; min-width: 0; }
body { margin: 0; font: 17px/1.5 system-ui, sans-serif; background: light-dark(#fff, #000); color: light-dark(#1c1c1e, #f2f2f7); }
main { max-width: 68rem; margin: 0 auto; padding: 2rem max(1.25rem, env(safe-area-inset-left)) 4rem; }
h1 { font-size: clamp(1.9rem, 6vw, 2.75rem); line-height: 1.1; margin: 0 0 .5rem; text-wrap: balance; overflow-wrap: anywhere; }
h2 { font-size: 1.3rem; margin: 2.5rem 0 1rem; }
h3 { font-size: 1.05rem; line-height: 1.3; margin: 0; overflow-wrap: anywhere; }
p { margin: 0; text-wrap: pretty; }
a { color: var(--tint); }
.dim { color: var(--dim); font-size: .95rem; }
form.search { margin: 1.5rem 0 0; }
input, textarea { font: inherit; color: inherit; width: 100%; padding: .7rem 1rem; border: 1px solid var(--line); border-radius: .9rem; background: var(--well); }
.grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 17rem), 1fr)); gap: 1.75rem 1.25rem; }
.grid a { color: inherit; text-decoration: none; }
.map { display: block; width: 100%; background: var(--well); border-radius: 1rem; }
.grid .map { aspect-ratio: 4 / 3; object-fit: contain; padding: .75rem; margin-bottom: .75rem; }
figure { margin: 0 0 1.75rem; } figure .map { max-height: 80vh; object-fit: contain; padding: .5rem; } figcaption { margin-bottom: .5rem; }
.back { display: inline-block; margin-bottom: 1rem; text-decoration: none; }
.detail { display: grid; gap: 2.5rem; grid-template-columns: minmax(0, 1fr); margin-top: 2rem; }
@media (min-width: 60rem) { .detail { grid-template-columns: minmax(0, 1fr) 19rem; } aside { position: sticky; top: 2rem; align-self: start; order: 2; } }
aside h2 { margin-top: 0; } ol { margin: 0; padding-left: 1.4rem; } li { margin-bottom: 1.25rem; } li .dim { margin-top: .35rem; }
.button, button { display: inline-block; font: inherit; font-weight: 600; border: 0; border-radius: 999px; padding: .6rem 1.2rem; background: var(--fill); color: #fff; text-decoration: none; cursor: pointer; }
button.quiet { background: var(--well); color: inherit; } button.danger { background: #c62828; }
details { margin-top: 1.5rem; } summary { cursor: pointer; color: var(--dim); } details form > * { margin-top: .75rem; }
:focus-visible { outline: 3px solid var(--tint); outline-offset: 3px; }
article { border-top: 1px solid var(--line); padding: 2rem 0; } .row { display: flex; flex-wrap: wrap; gap: .75rem; margin: 1rem 0; } .words { font-size: .9rem; max-height: 16rem; overflow: auto; overflow-wrap: anywhere; }
`;

export function respond(lang: Language, title: string, body: Markup, options: { status?: number; isPrivate?: boolean } = {}): Response {
  const nonce = crypto.randomUUID();
  const page = html`<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta property="og:site_name" content="CiRCLES">
<meta property="og:title" content="${title}">
<title>${title}</title>
<style nonce="${nonce}">${new Markup(STYLE)}</style>
</head>
<body><main>${body}</main></body>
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

export function listPage(lang: Language, entries: GallerySummary[], query: string): Response {
  const text = GALLERY_STRINGS[lang];
  const today = new Date(Date.now() + 9 * 60 * 60 * 1000).toISOString().slice(0, 10);
  const upcoming = entries.filter((entry) => entry.eventDate >= today).reverse();
  const past = entries.filter((entry) => entry.eventDate < today);
  const section = (title: string, items: GallerySummary[]) =>
    items.length > 0 && html`<h2>${title}</h2>
<div class="grid">${items.map((entry) => html`<a href="/gallery/${entry.id}">
<img class="map" src="/gallery/${entry.id}/preview.svg?v=${entry.updated}" alt="" loading="lazy">
<h3>${entry.name}</h3>
<p class="dim">${date(entry.eventDate, lang)}</p>
<p class="dim">${text.maps(entry.maps)} ・ ${text.areas(entry.areas)}</p>
</a>`)}</div>`;
  return respond(lang, text.title, html`<h1>${text.title}</h1>
<p>${text.intro}</p>
<form class="search" action="/gallery" role="search"><input type="search" name="q" value="${query}" placeholder="${text.search}" aria-label="${text.search}" maxlength="100"></form>
${section(text.upcoming, upcoming)}
${section(text.past, past)}
${entries.length === 0 && html`<h2>${query ? text.noResults : text.empty}</h2>`}`);
}

export function detailPage(lang: Language, id: string, map: GalleryMap, isReported: boolean): Response {
  const text = GALLERY_STRINGS[lang];
  const days = new Map(map.days.map((day) => [day.id, day.label]));
  return respond(lang, map.name, html`<a class="back" href="/gallery">‹ ${text.title}</a>
<h1>${map.name}</h1>
<p class="dim">${date(map.eventDate, lang)} ・ ${text.maps(map.maps.length)} ・ ${text.areas(areaCount(map.maps))}</p>
<div class="detail">
<aside>
<h2>${text.useTitle}</h2>
<ol>
<li><a href="${map.source}" rel="noopener nofollow ugc">${text.official}</a><p class="dim">${text.officialNote}</p></li>
<li><a class="button" href="circles-app://gallery?i=${id}">${text.open}</a><p class="dim">${text.openNote}</p></li>
</ol>
<a href="${APP_STORE}">${text.get}</a>
${isReported
    ? html`<details open><summary>${text.reported}</summary></details>`
    : html`<details><summary>${text.report}</summary>
<form method="post" action="/gallery/${id}/report">
<textarea name="reason" rows="3" maxlength="500" required aria-label="${text.reportNote}" placeholder="${text.reportNote}"></textarea>
<button>${text.send}</button>
</form></details>`}
</aside>
<section>${map.maps.map((page) => html`<figure>
<figcaption><h3>${page.name}</h3><span class="dim">${days.get(page.dayID) ?? ""} ・ ${text.areas(page.spaces.length)}</span></figcaption>
<a href="/gallery/${id}/${page.id}.svg?v=${map.revision}"><img class="map" src="/gallery/${id}/${page.id}.svg?v=${map.revision}" alt="${page.name}"></a>
</figure>`)}</section>
</div>`);
}

export function missingPage(lang: Language): Response {
  const text = GALLERY_STRINGS[lang];
  return respond(lang, text.title, html`<h1>${text.missing}</h1><p><a href="/gallery">${text.title}</a></p>`, { status: 404 });
}
