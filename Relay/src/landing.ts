import type { AttestEnv } from "./attest";

const APP_STORE = "https://apps.apple.com/app/id6504527248";

interface Strings {
  title: string;
  body: string;
  open: string;
  get: string;
  broken: string;
}

const STRINGS: { [language: string]: Strings } = {
  en: {
    title: "Someone shared a map with you",
    body: "You can view it in CiRCLES for iPhone and iPad.",
    open: "Open in CiRCLES",
    get: "Get CiRCLES on the App Store",
    broken: "This link is incomplete. Ask for it to be sent again.",
  },
  ja: {
    title: "マップが共有されました",
    body: "iPhoneまたはiPadのCiRCLESで見ることができます。",
    open: "CiRCLESで開く",
    get: "App StoreでCiRCLESを入手",
    broken: "リンクが不完全です。もう一度送ってもらってください。",
  },
  ko: {
    title: "지도가 공유되었습니다",
    body: "iPhone 또는 iPad용 CiRCLES에서 볼 수 있습니다.",
    open: "CiRCLES에서 열기",
    get: "App Store에서 CiRCLES 받기",
    broken: "링크가 완전하지 않습니다. 다시 보내 달라고 요청하세요.",
  },
  "zh-Hans": {
    title: "有人与你共享了地图",
    body: "可在 iPhone 或 iPad 版 CiRCLES 中查看。",
    open: "在 CiRCLES 中打开",
    get: "在 App Store 获取 CiRCLES",
    broken: "此链接不完整，请让对方重新发送。",
  },
  "zh-Hant": {
    title: "有人與你共享了地圖",
    body: "可在 iPhone 或 iPad 版 CiRCLES 中檢視。",
    open: "在 CiRCLES 中打開",
    get: "在 App Store 取得 CiRCLES",
    broken: "此連結不完整，請對方重新傳送。",
  },
};

function language(header: string | null): string {
  for (const part of (header ?? "").split(",")) {
    const tag = part.split(";")[0].trim().toLowerCase();
    if (tag.startsWith("zh")) return /hant|tw|hk|mo/.test(tag) ? "zh-Hant" : "zh-Hans";
    const base = tag.split("-")[0];
    if (base in STRINGS) return base;
  }
  return "en";
}

export function landing(request: Request, id: string): Response {
  const lang = language(request.headers.get("Accept-Language"));
  const text = STRINGS[lang];
  const nonce = crypto.randomUUID();
  const html = `<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<meta property="og:site_name" content="CiRCLES">
<meta property="og:title" content="${text.title}">
<meta property="og:description" content="${text.body}">
<title>${text.title}</title>
<style nonce="${nonce}">
:root { color-scheme: light dark; --tint: #5b7cf0; }
body { margin: 0; min-height: 100dvh; display: grid; place-items: center; font: 17px/1.5 system-ui, sans-serif; }
main { max-width: 22rem; padding: 2rem; text-align: center; }
h1 { font-size: 1.5rem; line-height: 1.25; margin: 0 0 .75rem; text-wrap: balance; }
p { margin: 0 0 1.75rem; opacity: .7; text-wrap: pretty; }
a { display: block; padding: .8rem 1.25rem; border-radius: 999px; font-weight: 600; text-decoration: none; color: var(--tint); }
#open { background: var(--tint); color: #fff; margin-bottom: .5rem; }
[hidden] { display: none; }
</style>
</head>
<body>
<main>
<h1>${text.title}</h1>
<p id="body">${text.body}</p>
<a id="open" hidden>${text.open}</a>
<a href="${APP_STORE}">${text.get}</a>
</main>
<script nonce="${nonce}">
const key = location.hash.slice(1);
const open = document.getElementById("open");
if (/^[A-Za-z0-9_-]{22}$/.test(key)) {
  open.href = "circles-app://map?i=${id}&k=" + key;
  open.hidden = false;
} else {
  document.getElementById("body").textContent = ${JSON.stringify(text.broken)};
}
</script>
</body>
</html>`;
  return new Response(request.method === "HEAD" ? null : html, {
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Content-Security-Policy": `default-src 'none'; style-src 'nonce-${nonce}'; script-src 'nonce-${nonce}'; base-uri 'none'; frame-ancestors 'none'`,
      "Referrer-Policy": "no-referrer",
      "Cache-Control": "no-store",
    },
  });
}

export function appSiteAssociation(env: AttestEnv): Response {
  return Response.json({
    applinks: {
      details: [{
        appIDs: [`${env.APP_ATTEST_TEAM_ID}.${env.APP_ATTEST_BUNDLE_ID}`],
        components: [{ "/": "/m/*", "#": "?".repeat(22) }],
      }],
    },
  });
}
