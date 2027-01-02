# CirclesRelay

Store-and-forward relay for the shared Buys feature of the CiRCLES apps: one Cloudflare Worker, one Durable Object per room, and WebSockets. The wire protocol both apps speak, over the relay and over Bluetooth, is documented byte by byte in [PROTOCOL.html](PROTOCOL.html).

## Develop and deploy

```bash
npm install && npm test
npm run dev
npm run deploy
```

There is one relay, `circles-relay`, served at `circles.ktgk.app`. Cloudflare Workers Builds deploys it from `main` whenever `Relay/` changes, after `npm ci && npm run typecheck && npm test` passes; other branches only upload a preview version. Local app builds point at `npm run dev` with attestation turned off in `.dev.vars` (see below), since development-signed builds cannot pass App Attest against production. App Attest and Play Integrity are verified before any room is accessed. Room and device HMACs are verified before the WebSocket is accepted; refused upgrades return an HTTP error with `{ t: "err", c, m }`, and there are no pending unauthenticated sockets. Room keys arrive from clients at runtime and live only in each object's storage, but the push path (below) does need Worker secrets.

## Push wake-ups

A member whose app is suspended is woken with a content-free push so it can reconnect and catch up. The relay never sees plaintext, so it never composes the notification body. Tokens ride in on `hello` and expire with the room.

Secrets, set with `npx wrangler secret put NAME`, or in a gitignored `.dev.vars` for `wrangler dev`:

| Secret | Where it comes from |
| --- | --- |
| `APNS_SANDBOX_KEY_P8` | APNs auth key `.p8`, whole PEM body |
| `APNS_SANDBOX_KEY_ID` | The 10-character key ID for that key |
| `APNS_PRODUCTION_KEY_P8` | A second APNs auth key, for production tokens |
| `APNS_PRODUCTION_KEY_ID` | The 10-character key ID for that key |
| `FCM_SERVICE_ACCOUNT` | Firebase service-account JSON, verbatim |

`APNS_TEAM_ID` and `APNS_TOPIC` are plain vars in `wrangler.jsonc`. An environment whose key is missing is skipped silently — devices on the other environment still get woken.

## Shared images

Item photos live in the dedicated `circles-relay-images` R2 bucket, sealed by the clients, so the relay only ever holds ciphertext. A push cannot carry them (APNs and FCM stop at about 4 KB), so the content-free wake-up tells members to fetch, and retention is kept short instead: an image is deleted as soon as every other device in the room has acknowledged it, and after 24 hours regardless. A member who joins after that sees the item without its photo.

A client asks for a slot over its attested socket, which returns a random 128-bit id that doubles as the capability for `PUT` and `GET /r/<room>/i/<id>`. Uploads over 1 MiB are refused from `Content-Length` before the body is read, and the body streams through a `FixedLengthStream` into R2, so a false length fails without the image ever being buffered.

Create the bucket before deploying: `npx wrangler r2 bucket create circles-relay-images`.

## Map links

A shared custom map is a `.circlesmap` file sealed by the app and stored under `m/<id>/<upload>` in the same R2 bucket, with one `Drop` Durable Object per link holding its owner key and expiry. The decryption key is the fragment of the link, `https://circles.ktgk.app/m/<id>#<key>`, so browsers never send it here.

`PUT`, `GET` and `DELETE /m/<id>` need an `X-Circles-Drop` claim and attestation bound to it. A `GET` without a claim is a browser, and gets a page that opens the app instead of the file, so the relay cannot be used as a file host. The sharer picks the expiry, up to 90 days; the object's alarm deletes the file then. The owner key lets the sharer replace the map behind an existing link, or delete it early. Every upload writes its own object and is published only if the map was not deleted or replaced while it was in flight; the alarm sweeps objects left behind. Files over 10 MiB are refused from `Content-Length`, and one IP may upload 10 a minute (`DROP_LIMITER`).

`/.well-known/apple-app-site-association` lets iOS open links with a complete key straight in the app, using the `APP_ATTEST_TEAM_ID` and `APP_ATTEST_BUNDLE_ID` vars. The page is for everyone else.

The `v3` migration adds the `DROP` binding and `Drop` class. No new bucket or secret is needed.

## Device attestation

The WebSocket upgrade must carry `X-Circles-Hello`, the base64url-encoded UTF-8 JSON hello, and `X-Circles-Attest`, the base64url-encoded UTF-8 JSON evidence bound to those exact hello bytes, proving the socket belongs to a genuine build on genuine hardware — App Attest from Apple platforms, Play Integrity from Android. It is a tagged union with no default branch: an unrecognised kind is refused rather than waved through. See `PROTOCOL.html` for the wire format and what each path checks.

**Attestation is always on, and there is no way to turn it off on a deployed relay.** It needs no
variable to enable it: with nothing configured at all, every hello must carry evidence that
verifies, and an upgrade that does not is refused with HTTP 401. There is deliberately no production switch —
`ATTEST_MODE` is not in `wrangler.jsonc` and setting it as a secret does nothing.

It can only be turned down on a local run, which needs **both** of:

| Variable | Set in | Effect |
| --- | --- | --- |
| `ATTEST_DEV_OVERRIDE` | `.dev.vars` only — never a secret | Permits `ATTEST_MODE` to be honoured at all |
| `ATTEST_MODE` | `.dev.vars` | `optional` to let unattested devices join, `off` to skip checking entirely |

Both are required, and the request must have arrived on a loopback host — `localhost`,
`127.0.0.1`, `::1`, or `10.0.2.2` for the Android emulator. A deployed relay fails both the
host test and, unless someone deliberately puts `ATTEST_DEV_OVERRIDE` in its secrets, the
variable test. Anything other than `optional` or `off` falls back to required, so a typo cannot
open it either.

The host is read from the request at the WebSocket upgrade, not from anything a client sends in
a frame, so a peer cannot claim to be local.

Requiring it has teeth: it locks out any client that cannot attest, permanently. That is the
Simulator, Mac and Catalyst builds, app extensions — `SharedBuysWidget` included — and Android
devices with no Play services.

Clients know the difference between a refusal they can retry and one they cannot. A hello that carried no evidence and came back HTTP 401 is permanent, so both apps surface it and stop reconnecting rather than retrying every 30 seconds for the life of the room; a refusal after evidence *was* sent resets the stored key/provider and retries.

The plain vars are `APP_ATTEST_TEAM_ID`, `APP_ATTEST_BUNDLE_ID`, `APP_ATTEST_ENVIRONMENT` (`production`, or `development` to also accept development-signed attestations), `PLAY_PACKAGE_NAME` and `PLAY_MIN_VERDICT` (`basic`, `device` or `strong`).

| Secret | Where it comes from |
| --- | --- |
| `PLAY_SERVICE_ACCOUNT` | Service-account JSON with the Play Integrity API enabled; falls back to `FCM_SERVICE_ACCOUNT` when unset |

## Admission rollout

Both clients send the hello in `X-Circles-Hello` instead of sending it as the first WebSocket message. Each header decodes to at most 16 KiB. Missing or invalid attestation returns HTTP 403, and more than 30 attestation checks a minute from one IP (`ATTEST_LIMITER`) returns HTTP 429, both before the room namespace is accessed. A bad or stale hello and invalid room/device credentials return HTTP 401 or another error before any socket is accepted; clients only discard attestation state on 403. Accepted sockets receive `held` followed by `ops` immediately.

The `v2` migration adds the `IDENTITY` binding and SQLite-backed `Identity` class. Identity objects store App Attest enrollment and monotonically increasing assertion counters independently of rooms; only a verified enrollment is persisted, and enrollment of the same key is refused. Play Integrity tokens are decoded once before room routing.

Deploy the updated clients together with the relay protocol change. Existing iOS installations reset their old key on the first HTTP 401 and enroll a fresh key on retry. Old clients that send hello after opening a socket are rejected. Local development overrides remain limited to loopback hosts.

## Map gallery

`/gallery` shows the event name, date, areas and their names, and a link to the organiser's official map. The gallery never holds the map image, circles or notes. `galleryMap.ts` rebuilds every upload from known fields. Readers get the official map themselves, and the app lines the areas up with it using the small fingerprint stored with each map.

| Path | What it returns |
| --- | --- |
| `GET /gallery?q=`, `GET /gallery/<id>` | Web pages in the reader's language |
| `GET /gallery/<id>/<map>.svg`, `/gallery/<id>/preview.svg` | Drawings of the areas |
| `POST /gallery/<id>/report` | Sends a report to the admin |
| `GET /g?q=`, `GET /g/<id>.json` | Public JSON for the apps. The index also accepts `/g.json`. |
| `PUT`, `GET`, `DELETE /g/<id>` with `X-Circles-Gallery` | Publish, check or withdraw, for the publisher's app only, attested like map links |

Old browser links at `/g` (with `Accept: text/html`) and `/g/<id>` redirect to the corresponding gallery pages. Individual `/gallery/<id>` links can open the map in CiRCLES. The index and search stay in the browser.

Everything lives in one `Gallery` Durable Object. A new or updated map waits as a draft until it is approved, and an approved version stays up while its update waits.

### Admin

Maps are approved and reports handled at `/admin`, protected by Cloudflare Access:

1. Create a self-hosted Access application for `circles.ktgk.app/admin` with a policy allowing your email.
2. Set `ACCESS_AUD` in `wrangler.jsonc` to the application's AUD tag. `ACCESS_TEAM_DOMAIN` is already set.

The Worker verifies the `Cf-Access-Jwt-Assertion` token on every admin request, and `/admin` returns 404 while `ACCESS_AUD` is empty. Locally, put an `ADMIN_DEV_TOKEN` of at least 32 characters in `.dev.vars`, leave `ACCESS_AUD` empty, and open `http://127.0.0.1:8787/admin?dev=<ADMIN_DEV_TOKEN>` once.

The `v4` migration adds the `GALLERY` binding and `Gallery` class.
