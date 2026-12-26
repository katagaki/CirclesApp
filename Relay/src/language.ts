export type Language = "en" | "ja" | "ko" | "zh-Hans" | "zh-Hant";

export function language(header: string | null): Language {
  for (const part of (header ?? "").split(",")) {
    const tag = part.split(";")[0].trim().toLowerCase();
    if (tag.startsWith("zh")) return /hant|tw|hk|mo/.test(tag) ? "zh-Hant" : "zh-Hans";
    const base = tag.split("-")[0];
    if (base === "en" || base === "ja" || base === "ko") return base;
  }
  return "en";
}
