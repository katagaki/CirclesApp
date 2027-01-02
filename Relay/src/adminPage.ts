import { areaCount, type GalleryMap } from "./galleryMap";
import { respond } from "./galleryPages";
import type { PendingMap, Report } from "./galleryStore";
import { html } from "./html";

const STYLE = `
a:hover { text-decoration: underline; }
button { cursor: pointer; }
section { margin-top: 2.25rem; }
article { padding-block: 1.25rem; border-top: 1px solid var(--separator); }
article h3 { margin-bottom: .15rem; }
article > p + p { margin-top: .5rem; }
form { display: flex; flex-wrap: wrap; gap: .6rem; margin-block: 1rem; }
figure { margin-bottom: 1.25rem; }
.url { overflow-wrap: anywhere; }
.names { max-height: 12rem; overflow: auto; overflow-wrap: anywhere; }
`;

function words(map: GalleryMap): string {
  const labels = map.maps.flatMap((page) => page.spaces.map((space) => space.name ?? space.block));
  return [...new Set(labels)].join(", ");
}

function time(milliseconds: number): string {
  return new Intl.DateTimeFormat("en", { dateStyle: "medium", timeStyle: "short", timeZone: "Asia/Tokyo" }).format(milliseconds);
}

export function adminPage(queue: { maps: PendingMap[]; total: number }, reports: Report[]): Response {
  const reported = reports.map((report) => html`<article>
<h3><a href="/gallery/${report.id}">${report.name}</a></h3>
<p class="secondary">Reported ${time(report.created)}</p>
<p>${report.reason}</p>
<form method="post" action="/admin/${report.id}">
<button class="plain" name="action" value="dismiss">Dismiss Reports</button><button class="destructive" name="action" value="remove">Remove from Gallery</button>
</form>
</article>`);
  const waiting = queue.maps.map((entry) => {
    const map = JSON.parse(entry.draft) as GalleryMap;
    const areas = areaCount(map.maps);
    return html`<article>
<h3>${map.name}</h3>
<p class="secondary">${entry.isUpdate ? "Update" : "New map"} submitted ${time(entry.submitted)}</p>
<p>Event date ${map.eventDate} · ${areas} ${areas === 1 ? "area" : "areas"}</p>
<p class="url"><a href="${map.source}" rel="noopener noreferrer">${map.source}</a></p>
<form method="post" action="/admin/${entry.id}">
<input type="hidden" name="submitted" value="${entry.submitted}">
<button name="action" value="approve">Approve</button><button class="destructive" name="action" value="reject">Reject</button>
</form>
${map.maps.map((page) => html`<figure><figcaption>${page.name}</figcaption><img class="map" src="/admin/${entry.id}/${page.id}.svg?v=${entry.submitted}" alt=""></figure>`)}
<h3>Area labels</h3>
<p class="names secondary">${words(map)}</p>
</article>`;
  });
  return respond("en", "CiRCLES Admin", html`<a href="/gallery">‹ Map Gallery</a>`, html`<h1>Review</h1>
${reported.length > 0 && html`<section><h2>${reports.length} ${reports.length === 1 ? "report" : "reports"}</h2>${reported}</section>`}
<section><h2>${queue.total > 0 ? `${queue.total} waiting` : "No maps waiting"}</h2>${waiting}</section>`, { isPrivate: true, style: STYLE });
}
