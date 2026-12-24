import type { Language } from "./language";

export interface GalleryStrings {
  title: string;
  intro: string;
  search: string;
  clear: string;
  upcoming: string;
  past: string;
  empty: string;
  noResults: string;
  maps: (count: number) => string;
  areas: (count: number) => string;
  useTitle: string;
  official: string;
  officialNote: string;
  open: string;
  openNote: string;
  get: string;
  report: string;
  reportNote: string;
  send: string;
  reported: string;
  missing: string;
}

export const GALLERY_STRINGS: { [language in Language]: GalleryStrings } = {
  en: {
    title: "Map Gallery",
    intro: "Booths and areas marked by other people, ready to use on the official map.",
    search: "Search events",
    clear: "Clear search",
    upcoming: "Upcoming",
    past: "Past events",
    empty: "No maps yet. Share one from CiRCLES on your iPhone or iPad.",
    noResults: "No events found.",
    maps: (count) => `${count} ${count === 1 ? "map" : "maps"}`,
    areas: (count) => `${count} ${count === 1 ? "area" : "areas"}`,
    useTitle: "Use this map",
    official: "Get the official map",
    officialNote: "Save the map from the organizer's site. It isn't included here.",
    open: "Open in CiRCLES",
    openNote: "Choose the file you saved. The areas are added for you.",
    get: "Get CiRCLES on the App Store",
    report: "Report a problem",
    reportNote: "What's wrong with this map?",
    send: "Send",
    reported: "Thanks. We'll take a look.",
    missing: "This map isn't in the gallery.",
  },
  ja: {
    title: "マップギャラリー",
    intro: "ほかの人が登録したブースやエリアを、公式マップに重ねて使えます。",
    search: "イベントを検索",
    clear: "検索をクリア",
    upcoming: "これから開催",
    past: "過去のイベント",
    empty: "まだマップがありません。iPhoneまたはiPadのCiRCLESから公開できます。",
    noResults: "イベントが見つかりません。",
    maps: (count) => `マップ${count}枚`,
    areas: (count) => `${count}エリア`,
    useTitle: "このマップを使う",
    official: "公式マップを入手",
    officialNote: "主催者のサイトからマップを保存してください。ここには含まれていません。",
    open: "CiRCLESで開く",
    openNote: "保存したファイルを選ぶと、エリアが追加されます。",
    get: "App StoreでCiRCLESを入手",
    report: "問題を報告",
    reportNote: "このマップの問題を教えてください。",
    send: "送信",
    reported: "ありがとうございます。確認します。",
    missing: "このマップはギャラリーにありません。",
  },
  ko: {
    title: "지도 갤러리",
    intro: "다른 사람이 표시한 부스와 구역을 공식 지도에 겹쳐 사용할 수 있습니다.",
    search: "이벤트 검색",
    clear: "검색 지우기",
    upcoming: "예정된 이벤트",
    past: "지난 이벤트",
    empty: "아직 지도가 없습니다. iPhone 또는 iPad용 CiRCLES에서 공개할 수 있습니다.",
    noResults: "이벤트를 찾을 수 없습니다.",
    maps: (count) => `지도 ${count}개`,
    areas: (count) => `구역 ${count}개`,
    useTitle: "이 지도 사용하기",
    official: "공식 지도 받기",
    officialNote: "주최 측 사이트에서 지도를 저장하세요. 여기에는 포함되어 있지 않습니다.",
    open: "CiRCLES에서 열기",
    openNote: "저장한 파일을 선택하면 구역이 추가됩니다.",
    get: "App Store에서 CiRCLES 받기",
    report: "문제 신고",
    reportNote: "이 지도에 어떤 문제가 있나요?",
    send: "보내기",
    reported: "감사합니다. 확인하겠습니다.",
    missing: "갤러리에 없는 지도입니다.",
  },
  "zh-Hans": {
    title: "地图库",
    intro: "将其他人标注的展位和区域叠加到官方地图上使用。",
    search: "搜索活动",
    clear: "清除搜索",
    upcoming: "即将举办",
    past: "往期活动",
    empty: "还没有地图。可在 iPhone 或 iPad 版 CiRCLES 中发布。",
    noResults: "未找到活动。",
    maps: (count) => `${count} 张地图`,
    areas: (count) => `${count} 个区域`,
    useTitle: "使用此地图",
    official: "获取官方地图",
    officialNote: "请从主办方网站保存地图，此处不提供。",
    open: "在 CiRCLES 中打开",
    openNote: "选择已保存的文件，即可添加区域。",
    get: "在 App Store 获取 CiRCLES",
    report: "报告问题",
    reportNote: "此地图有什么问题？",
    send: "发送",
    reported: "谢谢，我们会进行查看。",
    missing: "地图库中没有此地图。",
  },
  "zh-Hant": {
    title: "地圖庫",
    intro: "將其他人標註的攤位和區域疊加到官方地圖上使用。",
    search: "搜尋活動",
    clear: "清除搜尋",
    upcoming: "即將舉辦",
    past: "過往活動",
    empty: "還沒有地圖。可在 iPhone 或 iPad 版 CiRCLES 中發佈。",
    noResults: "找不到活動。",
    maps: (count) => `${count} 張地圖`,
    areas: (count) => `${count} 個區域`,
    useTitle: "使用此地圖",
    official: "取得官方地圖",
    officialNote: "請從主辦方網站儲存地圖，此處不提供。",
    open: "在 CiRCLES 中打開",
    openNote: "選擇已儲存的檔案，即可加入區域。",
    get: "在 App Store 取得 CiRCLES",
    report: "回報問題",
    reportNote: "此地圖有什麼問題？",
    send: "傳送",
    reported: "謝謝，我們會進行查看。",
    missing: "地圖庫中沒有此地圖。",
  },
};
