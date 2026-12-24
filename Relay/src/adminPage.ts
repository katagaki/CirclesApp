import { areaCount, type GalleryMap } from "./galleryMap";
import { brandLink, respond, topBar } from "./galleryPages";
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
  const reported = reports.map((report) => html`<article class="admin-card">
<div class="admin-head">
<span class="badge danger">Reported</span>
<h3><a href="/gallery/${report.id}">${report.name}</a></h3>
</div>
<p class="dim num">${time(report.created)}</p>
<p class="quote">${report.reason}</p>
<form method="post" action="/admin/${report.id}">
<p class="row"><button class="quiet" name="action" value="dismiss">Dismiss Reports</button><button class="danger" name="action" value="remove">Remove from Gallery</button></p>
</form>
</article>`);
  const waiting = queue.maps.map((entry) => {
    const map = JSON.parse(entry.draft) as GalleryMap;
    return html`<article class="admin-card">
<div class="admin-head">
<span class="badge ${entry.isUpdate ? "warn" : "accent"}">${entry.isUpdate ? "Update" : "New"}</span>
<h3>${map.name}</h3>
</div>
<div class="card-meta">
<span class="badge">${map.eventDate}</span>
<span class="badge">${areaCount(map.maps)} areas</span>
<span class="badge">Sent ${time(entry.submitted)}</span>
</div>
<a class="admin-url" href="${map.source}" rel="noopener noreferrer">${map.source}</a>
<form method="post" action="/admin/${entry.id}">
<input type="hidden" name="submitted" value="${entry.submitted}">
<p class="row"><button name="action" value="approve">Approve</button><button class="danger" name="action" value="reject">Reject</button></p>
</form>
<div class="admin-maps">${map.maps.map((page) => html`<figure><figcaption>${page.name}</figcaption><img class="map" src="/admin/${entry.id}/${page.id}.svg?v=${entry.submitted}" alt=""></figure>`)}</div>
<p class="words">${words(map)}</p>
</article>`;
  });
  const header = topBar(
    html`<div class="bar-group">${brandLink("/admin", "CiRCLES")}<span class="badge accent">Admin</span></div>`,
    html`<a class="nav-pill" href="/gallery">Map Gallery</a>`,
  );
  return respond("en", "CiRCLES Admin", html`<div class="hero">
<h1>Map Gallery</h1>
<div class="meta-row">
<span class="badge ${queue.total > 0 ? "accent" : ""}">${queue.total} waiting</span>
<span class="badge ${reports.length > 0 ? "danger" : ""}">${reports.length} reported</span>
</div>
</div>
${reported.length > 0 && html`<div class="section-head"><h2>Reports</h2><span class="badge danger">${reports.length}</span></div><div class="stack">${reported}</div>`}
<div class="section-head"><h2>${waiting.length > 0 ? "Waiting for approval" : "Nothing is waiting"}</h2>${waiting.length > 0 && html`<span class="badge">${waiting.length}</span>`}</div>
${waiting.length > 0 && html`<div class="stack">${waiting}</div>`}`, { isPrivate: true, header });
}
