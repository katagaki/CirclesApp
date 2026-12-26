import { refuseAdmin } from "./access";
import { adminPage } from "./adminPage";
import { galleryStore, readForm, redirect, svg } from "./gallery";
import type { GalleryMap } from "./galleryMap";
import type { Env } from "./index";

const TARGET = /^\/admin\/([0-9a-f]{32})(?:\/(\d{1,8})\.svg)?$/;

export async function routeAdmin(request: Request, env: Env, url: URL): Promise<Response> {
  const refusal = await refuseAdmin(request, env, url);
  if (refusal) return refusal;
  const [, id, page] = TARGET.exec(url.pathname) ?? [];
  if (request.method === "POST" && id && !page) {
    if (request.headers.get("Origin") !== url.origin) return new Response("bad origin", { status: 403 });
    return decide(request, env, id);
  }
  if (request.method !== "GET") return new Response("method not allowed", { status: 405 });
  if (id && page) {
    const draft = await galleryStore(env).draft(id);
    return draft ? svg(JSON.parse(draft) as GalleryMap, page) : new Response("not found", { status: 404 });
  }
  if (url.pathname !== "/admin") return redirect("/admin");
  const store = galleryStore(env);
  return adminPage(await store.pending(), await store.reports());
}

async function decide(request: Request, env: Env, id: string): Promise<Response> {
  const form = await readForm(request);
  const store = galleryStore(env);
  switch (form?.get("action")) {
    case "approve":
    case "reject":
      if (await store.review(id, Number(form.get("submitted")), form.get("action") === "approve")) break;
      return new Response("This map changed after you opened the page. Go back and reload.", { status: 409 });
    case "dismiss":
      await store.dismissReports(id);
      break;
    case "remove":
      await store.remove(id);
      break;
    default:
      return new Response("bad request", { status: 400 });
  }
  return redirect("/admin");
}
