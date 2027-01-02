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
  missingNote: string;
}

export const GALLERY_STRINGS: { [language in Language]: GalleryStrings } = {
  en: {
    title: "Map Gallery",
    intro: "Booth and area layouts shared by users. Use them with each event's official map in CiRCLES.",
    search: "Search events",
    clear: "Clear search",
    upcoming: "Upcoming",
    past: "Past events",
    empty: "No maps yet. Publish one from CiRCLES on iPhone or iPad.",
    noResults: "No events found.",
    maps: (count) => `${count} ${count === 1 ? "map" : "maps"}`,
    areas: (count) => `${count} ${count === 1 ? "area" : "areas"}`,
    useTitle: "Use this map",
    official: "Get the official map",
    officialNote: "Save the PDF or image from the organizer's site. The map image isn't included here.",
    open: "Open in CiRCLES",
    openNote: "Choose the file you saved. CiRCLES recognizes the map and places the areas on it.",
    get: "Get CiRCLES on the App Store",
    report: "Report a problem",
    reportNote: "What's wrong with this map?",
    send: "Send",
    reported: "Report sent. Thank you.",
    missing: "Map not found",
    missingNote: "It may have been removed, or the link may be wrong.",
  },
  ja: {
    title: "マップギャラリー",
    intro: "ユーザーが公開したスペースやエリアの配置です。CiRCLESで公式マップに重ねて使えます。",
    search: "イベントを検索",
    clear: "検索をクリア",
    upcoming: "開催予定",
    past: "過去のイベント",
    empty: "まだマップがありません。iPhoneまたはiPadのCiRCLESから公開できます。",
    noResults: "イベントが見つかりません。",
    maps: (count) => `マップ${count}枚`,
    areas: (count) => `${count}エリア`,
    useTitle: "このマップを使う",
    official: "公式マップを入手",
    officialNote: "主催者のサイトからPDFまたは画像を保存してください。このギャラリーにマップの画像はありません。",
    open: "CiRCLESで開く",
    openNote: "保存したファイルを選ぶと、マップを認識してエリアが配置されます。",
    get: "App StoreでCiRCLESを入手",
    report: "問題を報告",
    reportNote: "このマップの問題を教えてください。",
    send: "送信",
    reported: "ご報告ありがとうございます。確認します。",
    missing: "マップが見つかりません",
    missingNote: "削除されたか、リンクが間違っている可能性があります。",
  },
  ko: {
    title: "지도 갤러리",
    intro: "사용자가 공개한 부스와 구역 배치입니다. CiRCLES에서 공식 지도에 겹쳐 사용할 수 있습니다.",
    search: "행사 검색",
    clear: "검색 지우기",
    upcoming: "예정된 행사",
    past: "지난 행사",
    empty: "아직 지도가 없습니다. iPhone 또는 iPad용 CiRCLES에서 공개할 수 있습니다.",
    noResults: "행사를 찾을 수 없습니다.",
    maps: (count) => `지도 ${count}장`,
    areas: (count) => `구역 ${count}개`,
    useTitle: "이 지도 사용하기",
    official: "공식 지도 받기",
    officialNote: "주최 측 사이트에서 PDF 또는 이미지를 저장하세요. 이 갤러리에는 지도 이미지가 없습니다.",
    open: "CiRCLES에서 열기",
    openNote: "저장한 파일을 선택하면 지도를 인식해 구역이 배치됩니다.",
    get: "App Store에서 CiRCLES 받기",
    report: "문제 신고",
    reportNote: "이 지도에 어떤 문제가 있나요?",
    send: "보내기",
    reported: "신고가 접수되었습니다. 확인하겠습니다.",
    missing: "지도를 찾을 수 없습니다",
    missingNote: "삭제되었거나 링크가 잘못되었을 수 있습니다.",
  },
  "zh-Hans": {
    title: "地图库",
    intro: "用户发布的摊位和区域标注，可在 CiRCLES 中叠加到官方地图上使用。",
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
    officialNote: "请从主办方网站保存 PDF 或图片。此处不含地图图片。",
    open: "在 CiRCLES 中打开",
    openNote: "选择已保存的文件，App 会识别地图并叠加区域。",
    get: "在 App Store 获取 CiRCLES",
    report: "报告问题",
    reportNote: "此地图有什么问题？",
    send: "发送",
    reported: "已收到报告，谢谢。",
    missing: "找不到此地图",
    missingNote: "该地图可能已被移除，或链接有误。",
  },
  "zh-Hant": {
    title: "地圖庫",
    intro: "使用者發佈的攤位與區域標註，可在 CiRCLES 中疊加到官方地圖上使用。",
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
    officialNote: "請從主辦單位網站儲存 PDF 或圖片。此處不含地圖圖片。",
    open: "在 CiRCLES 中開啟",
    openNote: "選擇已儲存的檔案，App 會辨識地圖並疊加區域。",
    get: "在 App Store 取得 CiRCLES",
    report: "回報問題",
    reportNote: "此地圖有什麼問題？",
    send: "送出",
    reported: "已收到回報，謝謝。",
    missing: "找不到此地圖",
    missingNote: "此地圖可能已被移除，或連結有誤。",
  },
};
