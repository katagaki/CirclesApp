import { areaCount, type GalleryMap } from "./galleryMap";
import { respond } from "./galleryPages";
import type { PendingMap, Report } from "./galleryStore";
import { html } from "./html";

function words(map: GalleryMap): string {
  const labels = map.maps.flatMap((page) => page.spaces.map((space) => space.name ?? space.block));
  return [...new Set(labels)].join(", ");
}

function time(milliseconds: number): string {
  return `${new Date(milliseconds).toISOString().slice(0, 16).replace("T", " ")} UTC`;
}

export function adminPage(queue: { maps: PendingMap[]; total: number }, reports: Report[]): Response {
  const reported = reports.map((report) => html`<article>
<h3><a href="/gallery/${report.id}">${report.name}</a></h3>
<p>${report.reason}</p>
<p class="dim">${time(report.created)}</p>
<form method="post" action="/admin/${report.id}">
<p class="row"><button class="quiet" name="action" value="dismiss">Dismiss Reports</button><button class="danger" name="action" value="remove">Remove from Gallery</button></p>
</form>
</article>`);
  const waiting = queue.maps.map((entry) => {
    const map = JSON.parse(entry.draft) as GalleryMap;
    return html`<article>
<h3>${map.name}</h3>
<p class="dim">${entry.isUpdate ? "Update" : "New"} ・ ${map.eventDate} ・ ${areaCount(map.maps)} areas ・ Sent ${time(entry.submitted)}</p>
<p><a href="${map.source}" rel="noopener noreferrer">${map.source}</a></p>
<form method="post" action="/admin/${entry.id}">
<input type="hidden" name="submitted" value="${entry.submitted}">
<p class="row"><button name="action" value="approve">Approve</button><button class="danger" name="action" value="reject">Reject</button></p>
</form>
${map.maps.map((page) => html`<figure><figcaption>${page.name}</figcaption><img class="map" src="/admin/${entry.id}/${page.id}.svg?v=${entry.submitted}" alt=""></figure>`)}
<p class="words">${words(map)}</p>
</article>`;
  });
  return respond("en", "CiRCLES Admin", html`<h1>Map Gallery</h1>
<p class="dim">${queue.total} waiting ・ ${reports.length} reported</p>
${reported.length > 0 && html`<h2>Reports</h2>${reported}`}
<h2>${waiting.length > 0 ? "Waiting for approval" : "Nothing is waiting"}</h2>
${waiting}`, { isPrivate: true });
}
