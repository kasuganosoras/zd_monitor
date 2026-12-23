const resName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'zd_monitor';

function postNUI(name, data = {}) {
  return fetch(`https://${resName}/${name}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  }).then((r) => r.json()).catch(() => ({}));
}

// 内联 Lucide SVG 图标（离线可用，零外部依赖）
const LUCIDE_PATHS = {
  users: '<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
  user: '<path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
  car: '<path d="M19 17h2c.6 0 1-.4 1-1v-3c0-.9-.7-1.7-1.5-1.9C18.7 10.6 16 10 16 10s-1.3-1.4-2.2-2.3c-.5-.4-1.1-.7-1.8-.7H5c-.6 0-1.1.4-1.4.9l-1.4 2.9A3.7 3.7 0 0 0 2 12v4c0 .6.4 1 1 1h2"/><circle cx="7" cy="17" r="2"/><path d="M9 17h6"/><circle cx="17" cy="17" r="2"/>',
  sliders: '<line x1="4" x2="4" y1="21" y2="14"/><line x1="4" x2="4" y1="10" y2="3"/><line x1="12" x2="12" y1="21" y2="12"/><line x1="12" x2="12" y1="8" y2="3"/><line x1="20" x2="20" y1="21" y2="16"/><line x1="20" x2="20" y1="12" y2="3"/><line x1="2" x2="6" y1="14" y2="14"/><line x1="10" x2="14" y1="8" y2="8"/><line x1="18" x2="22" y1="16" y2="16"/>',
  server: '<rect width="20" height="8" x="2" y="2" rx="2" ry="2"/><rect width="20" height="8" x="2" y="14" rx="2" ry="2"/><line x1="6" x2="6.01" y1="6" y2="6"/><line x1="6" x2="6.01" y1="18" y2="18"/>',
  wind: '<path d="M17.7 7.7a2.5 2.5 0 1 1 1.8 4.3H2"/><path d="M9.6 4.6A2 2 0 1 1 11 8H2"/><path d="M12.6 19.4A2 2 0 1 0 14 16H2"/>',
  shield: '<path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/>',
  zap: '<path d="M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"/>',
  eyeOff: '<path d="M10.733 5.076a10.744 10.744 0 0 1 11.205 6.575 1 1 0 0 1 0 .696 10.747 10.747 0 0 1-1.444 2.49"/><path d="M14.084 14.158a3 3 0 0 1-4.242-4.242"/><path d="M17.479 17.499a10.75 10.75 0 0 1-15.417-5.151 1 1 0 0 1 0-.696 10.75 10.75 0 0 1 4.446-5.143"/><path d="m2 2 20 20"/>',
  eye: '<path d="M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"/><circle cx="12" cy="12" r="3"/>',
  tag: '<path d="M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z"/><circle cx="7.5" cy="7.5" r=".5" fill="currentColor"/>',
  heart: '<path d="M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z"/>',
  mapPin: '<path d="M20 10c0 4.993-5.539 10.193-7.399 11.799a1 1 0 0 1-1.202 0C9.539 20.193 4 14.993 4 10a8 8 0 0 1 16 0"/><circle cx="12" cy="10" r="3"/>',
  compass: '<path d="m16.24 7.76-1.804 5.411a2 2 0 0 1-1.265 1.265L7.76 16.24l1.804-5.411a2 2 0 0 1 1.265-1.265z"/><circle cx="12" cy="12" r="10"/>',
  sparkles: '<path d="M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z"/>',
  wrench: '<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z"/>',
  droplet: '<path d="M12 22a7 7 0 0 0 7-7c0-2-1-3.9-3-5.5s-3.5-4-4-6.5c-.5 2.5-2 4.9-4 6.5C6 11.1 5 13 5 15a7 7 0 0 0 7 7z"/>',
  rotateCw: '<path d="M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8"/><path d="M21 3v5h-5"/>',
  trash: '<path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/>',
  power: '<path d="M12 2v10"/><path d="M18.4 6.6a9 9 0 1 1-12.77.04"/>',
  doorOpen: '<path d="M13 4h3a2 2 0 0 1 2 2v14"/><path d="M2 20h3"/><path d="M13 20h9"/><path d="M10 12v.01"/><path d="M13 4.562v16.157a1 1 0 0 1-1.242.97L5 20V5.562a2 2 0 0 1 1.515-1.94l4-1A2 2 0 0 1 13 4.561Z"/>',
  hash: '<line x1="4" x2="20" y1="9" y2="9"/><line x1="4" x2="20" y1="15" y2="15"/><line x1="10" x2="8" y1="3" y2="21"/><line x1="16" x2="14" y1="3" y2="21"/>',
  gauge: '<path d="m12 14 4-4"/><path d="M3.34 19a10 10 0 1 1 17.32 0"/>',
  plus: '<path d="M5 12h14"/><path d="M12 5v14"/>',
  megaphone: '<path d="m3 11 18-5v12L3 14v-3z"/><path d="M11.6 16.8a3 3 0 1 1-5.8-1.6"/>',
  snowflake: '<line x1="2" x2="22" y1="12" y2="12"/><line x1="12" x2="12" y1="2" y2="22"/><path d="m20 16-4-4 4-4"/><path d="m4 8 4 4-4 4"/><path d="m16 4-4 4-4-4"/><path d="m8 20 4-4 4 4"/>',
  alert: '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/><path d="M12 9v4"/><path d="M12 17h.01"/>',
  logOut: '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" x2="9" y1="12" y2="12"/>',
  ban: '<circle cx="12" cy="12" r="10"/><path d="m4.9 4.9 14.2 14.2"/>',
  magnet: '<path d="m6 15-4-4 6.75-6.77a7.79 7.79 0 0 1 11 11L13 22l-4-4 6.39-6.36a2.14 2.14 0 0 0-3-3L6 15"/>',
  chevronRight: '<path d="m9 18 6-6-6-6"/>',
  moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/>',
  flame: '<path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"/>',
  navigation: '<polygon points="3 11 22 2 13 21 11 13 3 11"/>',
  lock: '<rect width="18" height="11" x="3" y="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
  shieldAlert: '<path d="M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"/><path d="M12 8v4"/><path d="M12 16h.01"/>',
  wallet: '<path d="M19 7V4a1 1 0 0 0-1-1H5a2 2 0 0 0 0 4h15a1 1 0 0 1 1 1v4h-3a2 2 0 0 0 0 4h3a1 1 0 0 0 1-1v-2a1 1 0 0 0-1-1"/><path d="M3 5v14a2 2 0 0 0 2 2h15a1 1 0 0 0 1-1v-4"/>',
  clock: '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
  cloud: '<path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z"/>',
  pkg: '<path d="m7.5 4.27 9 5.15"/><path d="M21 8a2 2 0 0 0-1-1.73l-7-4a2 2 0 0 0-2 0l-7 4A2 2 0 0 0 3 8v8a2 2 0 0 0 1 1.73l7 4a2 2 0 0 0 2 0l7-4A2 2 0 0 0 21 16Z"/><path d="m3.3 7 8.7 5 8.7-5"/><path d="M12 22V12"/>',
  copy: '<rect width="14" height="14" x="8" y="8" rx="2" ry="2"/><path d="M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"/>',
  skull: '<circle cx="9" cy="12" r="1"/><circle cx="15" cy="12" r="1"/><path d="M8 20v2h8v-2"/><path d="m12.5 17-.5-1-.5 1h1z"/><path d="M16 20a2 2 0 0 0 1.56-3.25 8 8 0 1 0-11.12 0A2 2 0 0 0 8 20"/>'
};

function copyTextToClipboard(text) {
  const value = String(text || '');
  if (!value) return;
  try {
    const ta = document.createElement('textarea');
    ta.value = value;
    ta.setAttribute('readonly', '');
    ta.style.position = 'fixed';
    ta.style.left = '-9999px';
    document.body.appendChild(ta);
    ta.select();
    document.execCommand('copy');
    document.body.removeChild(ta);
  } catch {}
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(value).catch(() => {});
  }
}

function lucideSvg(name) {
  const path = LUCIDE_PATHS[name] || LUCIDE_PATHS.sliders;
  return `<svg class="lucide-svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${path}</svg>`;
}

const panel = document.getElementById('menu-panel');
const menuListEl = document.getElementById('menu-list');
const breadcrumbEl = document.getElementById('menu-breadcrumb');
const counterEl = document.getElementById('menu-counter');
const searchWrapEl = document.getElementById('players-search-wrap');
const searchEl = document.getElementById('player-search');
const refreshBtn = document.getElementById('btn-refresh-players');
const logoImg = document.getElementById('server-logo-img');
const logoFallback = document.getElementById('server-logo-fallback');
const keybindHints = document.getElementById('keybind-hints');
const menuVersionEl = document.getElementById('menu-version');

// 宽屏玩家总览
const rosterView = document.getElementById('roster-view');
const rosterGrid = document.getElementById('roster-grid');
const rosterCountEl = document.getElementById('roster-count');
const rosterSearchEl = document.getElementById('roster-search');
const rosterRefreshBtn = document.getElementById('roster-refresh');
const rosterBackBtn = document.getElementById('roster-back');
const rosterUpdatedEl = document.getElementById('roster-updated');
const rosterModalEl = document.getElementById('roster-modal');
const rosterModalActionsEl = document.getElementById('roster-modal-actions');
const rosterModalNameEl = document.getElementById('roster-modal-name');
const rosterModalMetaEl = document.getElementById('roster-modal-meta');
const rosterModalAvatarEl = document.getElementById('roster-modal-avatar');
const rosterModalCloseBtn = document.getElementById('roster-modal-close');
const rosterModalSubnavEl = document.getElementById('roster-modal-subnav');
const rosterModalSubtitleEl = document.getElementById('roster-modal-subtitle');
const rosterModalBackBtn = document.getElementById('roster-modal-back');

if (logoFallback) logoFallback.innerHTML = lucideSvg('server');
if (refreshBtn) refreshBtn.innerHTML = lucideSvg('rotateCw');
if (rosterRefreshBtn) rosterRefreshBtn.innerHTML = lucideSvg('rotateCw');

if (logoImg) {
  logoImg.addEventListener('load', () => {
    logoImg.classList.remove('hidden');
    if (logoFallback) logoFallback.classList.add('hidden');
  });
  logoImg.addEventListener('error', () => {
    logoImg.classList.add('hidden');
    if (logoFallback) logoFallback.classList.remove('hidden');
  });
}

const promptOverlay = document.getElementById('nui-prompt-overlay');
const promptTitle = document.getElementById('prompt-title');
const promptDesc = document.getElementById('prompt-desc');
const promptChips = document.getElementById('prompt-chips');
const promptInput = document.getElementById('prompt-input');
const promptConfirm = document.getElementById('prompt-confirm');
const promptCancel = document.getElementById('prompt-cancel');

const webOverlay = document.getElementById('web-admin-overlay');
const webFrame = document.getElementById('web-admin-frame');
const webLoading = document.getElementById('web-admin-loading');

let cachedPlayers = [];
let menuState = {
  noclip: false,
  godmode: false,
  superjump: false,
  invisible: false,
  showIds: false,
  unlimitedStamina: false,
  fastRun: false,
  fastSwim: false,
  noRagdoll: false,
  neverWanted: false,
  everyoneIgnores: false,
  stayInVehicle: false,
  vehGodmode: false,
  vehKeepClean: false,
  vehBulletproof: false,
  showCoords: false,
  nightVision: false,
  thermalVision: false,
  menuRight: false,
  spectating: false,
  inVehicle: false
};
let myServerId = null;
let selectedPlayer = null;
let rosterOpen = false;
let rosterQuery = '';
let rosterModalPlayer = null;
let rosterModalNode = 'playerActions';
let vehModInfo = null;
let vehInVehicle = false;
let webLoaded = false;
let savedVehicles = [];
let selectedSavedVehicle = null;
let userPerms = ['*'];
let menuCaps = {
  framework: 'standalone',
  money: false,
  items: false,
  accounts: [],
  wechat: false,
  welcome: false,
  status: false
};

function hasPerm(req) {
  if (!req) return true;
  if (Array.isArray(req)) return req.some((r) => hasPerm(r));
  if (!Array.isArray(userPerms) || userPerms.length === 0) return false;
  if (userPerms.includes('*') || userPerms.includes(req)) return true;
  const mod = String(req).split(':')[0];
  return Boolean(mod && userPerms.includes(`${mod}:*`));
}

const MOD_SLOT_NAMES = {
  0: '尾翼 (Spoiler)',
  1: '前保险杠 (Front Bumper)',
  2: '后保险杠 (Rear Bumper)',
  3: '侧裙 (Side Skirt)',
  4: '排气管 (Exhaust)',
  5: '防滚架 / 车架 (Frame)',
  6: '进气格栅 (Grille)',
  7: '引擎盖 (Hood)',
  8: '左翼子板 (Fender)',
  9: '右翼子板 (Right Fender)',
  10: '车顶 (Roof)',
  11: '引擎 (Engine)',
  12: '刹车 (Brakes)',
  13: '变速箱 (Transmission)',
  14: '喇叭 (Horns)',
  15: '悬挂 (Suspension)',
  16: '防弹护甲 (Armor)',
  25: '车牌架 (Plate Holder)',
  26: '个性化车牌框 (Vanity Plate)',
  27: '内饰风格 (Trim Design)',
  28: '车内摆件 (Ornaments)',
  29: '仪表台 (Dashboard)',
  30: '仪表盘表盘 (Dial)',
  31: '车门音响 (Door Speakers)',
  32: '座椅 (Seats)',
  33: '方向盘 (Steering Wheel)',
  34: '换挡杆 (Shift Lever)',
  35: '装饰铭牌 (Plaques)',
  36: '低音音响 (Speakers)',
  37: '后备箱 (Trunk)',
  38: '液压系统 (Hydraulics)',
  39: '引擎缸体 (Engine Block)',
  40: '空气滤清器 (Air Filter)',
  41: '平衡拉杆 (Struts)',
  42: '轮眉 (Arch Cover)',
  43: '天线 (Aerials)',
  44: '外饰件 (Trim)',
  45: '油箱 (Tank)',
  46: '车窗 (Windows)',
  48: '涂装 (Livery)'
};

const WHEEL_TYPES = [
  { id: 0, label: '跑车 (Sport)' },
  { id: 1, label: '肌肉车 (Muscle)' },
  { id: 2, label: '跳跳车 (Lowrider)' },
  { id: 3, label: 'SUV' },
  { id: 4, label: '越野 (Offroad)' },
  { id: 5, label: '改装街车 (Tuner)' },
  { id: 6, label: '摩托车 (Bike)' },
  { id: 7, label: '高端 (High End)' },
  { id: 8, label: "Benny's 原厂" },
  { id: 9, label: "Benny's 定制" },
  { id: 10, label: '方程式 (Open Wheel)' },
  { id: 11, label: '街头 (Street)' },
  { id: 12, label: '赛道 (Track)' }
];

const WINDOW_TINTS = [
  { id: 0, label: '无贴膜 (None)' },
  { id: 1, label: '纯黑 (Pure Black)' },
  { id: 2, label: '深烟色 (Dark Smoke)' },
  { id: 3, label: '浅烟色 (Light Smoke)' },
  { id: 4, label: '原厂 (Stock)' },
  { id: 5, label: '加长礼宾 (Limo)' },
  { id: 6, label: '绿色 (Green)' }
];

const PLATE_TYPES = [
  { id: 0, label: '白底蓝字 1' },
  { id: 1, label: '黑底黄字' },
  { id: 2, label: '蓝底黄字' },
  { id: 3, label: '白底蓝字 2' },
  { id: 4, label: '白底蓝字 3' },
  { id: 5, label: '北扬克顿 (North Yankton)' }
];

const XENON_COLORS = [
  { id: -1, label: '默认白' },
  { id: 0, label: '纯白' },
  { id: 1, label: '蓝色' },
  { id: 2, label: '电光蓝' },
  { id: 3, label: '薄荷绿' },
  { id: 4, label: '青柠绿' },
  { id: 5, label: '黄色' },
  { id: 6, label: '金黄' },
  { id: 7, label: '橙色' },
  { id: 8, label: '红色' },
  { id: 9, label: '粉红' },
  { id: 10, label: '亮粉' },
  { id: 11, label: '紫色' },
  { id: 12, label: '黑光紫' }
];

const NEON_COLORS = [
  { label: '纯白', r: 255, g: 255, b: 255 },
  { label: '电光蓝', r: 3, g: 83, b: 255 },
  { label: '薄荷绿', r: 0, g: 255, b: 140 },
  { label: '青柠绿', r: 94, g: 255, b: 1 },
  { label: '黄色', r: 255, g: 255, b: 0 },
  { label: '橙色', r: 255, g: 62, b: 0 },
  { label: '红色', r: 255, g: 1, b: 1 },
  { label: '亮粉', r: 255, g: 5, b: 190 },
  { label: '紫色', r: 35, g: 1, b: 255 },
  { label: '黑光紫', r: 15, g: 3, b: 255 }
];

const GTA_PAINT_COLORS = [
  [0, '金属黑'], [1, '石墨黑'], [2, '黑钢'], [3, '暗银'], [4, '银色'], [5, '蓝银'],
  [10, '铁灰'], [12, '哑光黑'], [13, '哑光灰'], [14, '哑光浅灰'],
  [27, '红色'], [28, '都灵红'], [29, '配方红'], [31, '优雅红'], [34, '酒红'], [36, '日落红'], [38, '橙色'], [39, '哑光红'],
  [42, '黄色'], [44, '竞速黄'], [50, '竞速绿'], [53, '亮绿'], [55, '哑光青柠'],
  [61, '午夜蓝'], [62, '深蓝'], [64, '蓝色'], [67, '钻石蓝'], [70, '超亮蓝'], [73, '竞速蓝'], [83, '哑光蓝'], [88, '出租车黄'], [89, '竞速黄2'],
  [92, '青柠绿'], [111, '冰白'], [112, '霜白'], [120, '镀铬 (Chrome)'], [131, '哑光冰白'],
  [135, '亮粉'], [136, '鲑鱼粉'], [137, '朱红粉'], [141, '黑蓝'], [142, '黑紫'], [145, '亮紫'], [148, '哑光紫'], [150, '熔岩红']
];

// 颜色总数由客户端从游戏读取（info.maxColor）：原版 0-159，新版本追加变色龙等 160+。
const GTA_PAINT_NAME_MAP = new Map(GTA_PAINT_COLORS);
const paintPaletteCache = new Map();

function paintPalette(maxColor) {
  const parsed = Number(maxColor);
  const max = Number.isFinite(parsed) ? Math.max(159, Math.min(255, Math.floor(parsed))) : 159;
  if (paintPaletteCache.has(max)) return paintPaletteCache.get(max);
  const list = [];
  for (let i = 0; i <= max; i += 1) {
    const name = GTA_PAINT_NAME_MAP.get(i) || (i >= 160 ? `变色龙 #${i}` : `颜色 #${i}`);
    list.push([i, name]);
  }
  paintPaletteCache.set(max, list);
  return list;
}

async function refreshVehModInfo() {
  const res = await postNUI('getVehicleModInfo');
  vehInVehicle = Boolean(res && res.inVehicle);
  vehModInfo = res && res.info ? res.info : null;
}

async function applyVehMod(payload) {
  const res = await postNUI('vehModAction', payload);
  if (res && res.info) {
    vehInVehicle = true;
    vehModInfo = res.info;
    renderMenu();
  }
}

async function openVehModsMenu() {
  await refreshVehModInfo();
  pushMenu('vehMods');
}

async function refreshSavedVehicles() {
  const res = await postNUI('getSavedVehicles');
  savedVehicles = (res && Array.isArray(res.vehicles)) ? res.vehicles : [];
}

async function promptSaveCurrentVehicle() {
  const name = await openPrompt({
    title: '保存当前载具',
    desc: '输入自定义保存名称（将保存改装、喷漆、车牌、霓虹灯等）',
    placeholder: '例如: 我的战车'
  });
  if (!name) return;
  const res = await postNUI('saveCurrentVehicle', { name });
  if (res && Array.isArray(res.vehicles)) {
    savedVehicles = res.vehicles;
    renderMenu();
  }
}
let promptResolver = null;
let lastLogoUrl = '';

let navStack = [{ id: 'root', selectedIndex: 0 }];

function currentNode() {
  return navStack[navStack.length - 1];
}

function pushMenu(id) {
  navStack.push({ id, selectedIndex: 0 });
  renderMenu();
}

function popMenu() {
  if (navStack.length > 1) {
    navStack.pop();
    renderMenu();
  } else {
    closeMenu();
  }
}

function closeMenu() {
  stopKeyRepeat();
  if (rosterOpen) {
    resetRosterUI();
    postNUI('toggleCursor', { set: false });
  }
  if (keybindHints) keybindHints.classList.add('hidden');
  if (panel) panel.classList.remove('cursor-active');
  if (!panel || panel.classList.contains('hidden')) return;
  panel.classList.add('hidden');
  postNUI('setTyping', { typing: false });
  postNUI('close');
}

function closeWebAdminUI() {
  if (!webOverlay || webOverlay.classList.contains('hidden')) return;
  webOverlay.classList.add('hidden');
  postNUI('closeWebAdmin');
}

if (webFrame) {
  webFrame.addEventListener('load', () => {
    if (webFrame.src && webFrame.src !== 'about:blank') {
      webLoaded = true;
      if (webLoading) webLoading.style.display = 'none';
    }
  });
}

function openPrompt({ title, desc = '', placeholder = '', defaultValue = '', chips = [] }) {
  return new Promise((resolve) => {
    stopKeyRepeat();
    promptResolver = resolve;
    postNUI('setTyping', { typing: true });
    promptTitle.textContent = title;
    if (desc) {
      promptDesc.textContent = desc;
      promptDesc.classList.remove('hidden');
    } else {
      promptDesc.classList.add('hidden');
    }
    promptChips.innerHTML = '';
    if (chips.length > 0) {
      promptChips.classList.remove('hidden');
      for (const ch of chips) {
        const label = typeof ch === 'object' ? ch.label : ch;
        const val = typeof ch === 'object' ? ch.value : ch;
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'nui-chip';
        b.textContent = label;
        b.onclick = () => {
          promptInput.value = String(val);
          promptInput.focus();
        };
        promptChips.appendChild(b);
      }
    } else {
      promptChips.classList.add('hidden');
    }
    promptInput.placeholder = placeholder;
    promptInput.value = defaultValue;
    promptOverlay.classList.remove('hidden');
    setTimeout(() => {
      promptInput.focus();
      promptInput.select();
    }, 10);
  });
}

function finishPrompt(val) {
  if (!promptResolver) return;
  const r = promptResolver;
  promptResolver = null;
  promptOverlay.classList.add('hidden');
  postNUI('setTyping', { typing: false });
  if (!panel.classList.contains('hidden')) {
    panel.focus();
  }
  r(val);
}

promptConfirm.onclick = () => finishPrompt(promptInput.value.trim());
promptCancel.onclick = () => finishPrompt(null);
promptInput.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    e.preventDefault();
    e.stopPropagation();
    finishPrompt(promptInput.value.trim());
  } else if (e.key === 'Escape') {
    e.preventDefault();
    e.stopPropagation();
    finishPrompt(null);
  }
});

searchEl.addEventListener('focus', () => {
  stopKeyRepeat();
  postNUI('setTyping', { typing: true });
});
searchEl.addEventListener('blur', () => {
  if (promptOverlay.classList.contains('hidden')) {
    postNUI('setTyping', { typing: false });
  }
});
searchEl.addEventListener('input', () => {
  currentNode().selectedIndex = 0;
  renderMenu();
});

function applyMenuAlignment() {
  const right = Boolean(menuState.menuRight);
  if (panel) panel.classList.toggle('align-right', right);
  if (keybindHints) keybindHints.classList.toggle('align-left', right);
}

function toggleSelf(key) {
  menuState[key] = !menuState[key];
  if (key === 'nightVision' && menuState.nightVision) menuState.thermalVision = false;
  if (key === 'thermalVision' && menuState.thermalVision) menuState.nightVision = false;
  if (key === 'menuRight') applyMenuAlignment();
  postNUI('selfAction', { action: key });
  renderMenu();
}

function getFilteredPlayers() {
  const q = (searchEl.value || '').toLowerCase().trim();
  return cachedPlayers.filter((p) => !q || String(p.id).includes(q) || (p.name || '').toLowerCase().includes(q));
}

function stopSpectateNow() {
  menuState.spectating = false;
  postNUI('selfAction', { action: 'stopSpectate' });
  renderMenu();
}

function getMenuSpec(id) {
  if (id === 'root') {
    const items = [];
    if (menuState.spectating) {
      items.push({ icon: 'eyeOff', label: '退出当前观战', danger: true, run: () => stopSpectateNow() });
    }
    if (hasPerm('players:view')) {
      items.push({ icon: 'users', label: '在线玩家列表', rightText: `${cachedPlayers.length} 人`, arrow: true, run: () => pushMenu('players') });
    }
    if (hasPerm('players:edit')) {
      items.push(
        { icon: 'user', label: '玩家相关选项', arrow: true, run: () => pushMenu('playerOpts') },
        { icon: 'car', label: '载具相关选项', arrow: true, run: async () => { await refreshVehModInfo(); menuState.inVehicle = vehInVehicle; pushMenu('vehicleOpts'); } }
      );
    }
    if (menuCaps.time && hasPerm('settings:edit')) {
      items.push({ icon: 'cloud', label: '世界环境选项', arrow: true, run: () => pushMenu('worldTime') });
    }
    if (hasPerm(['settings:edit', 'server:chat', 'players:edit']) || (menuCaps.items && hasPerm('players:inventory'))) {
      items.push({ icon: 'sliders', label: '其他功能选项', arrow: true, run: () => pushMenu('miscOpts') });
    }
    return {
      breadcrumb: '主菜单',
      items
    };
  }

  if (id === 'players') {
    const filtered = getFilteredPlayers();
    return {
      breadcrumb: '主菜单 › 在线玩家列表',
      showSearch: true,
      items: filtered.map((p) => ({
        badgeText: `#${p.id}`,
        label: p.name || `ID ${p.id}`,
        sub: `${p.ping}ms${p.inVehicle ? ' · 驾车中' : ''}`,
        arrow: true,
        run: () => {
          selectedPlayer = p;
          pushMenu('playerActions');
        }
      }))
    };
  }

  if (id === 'playerActions') {
    const p = selectedPlayer;
    if (!p) return { breadcrumb: '主菜单 › 在线玩家列表', items: [] };
    const exec = async (act, promptTitleText, payload = {}) => {
      let extra = '';
      if (promptTitleText) {
        const res = await openPrompt({
          title: promptTitleText,
          desc: '请输入执行原因',
          defaultValue: '违反服务器规定',
          placeholder: '请输入原因...'
        });
        if (!res) return;
        extra = res;
      }
      if (act === 'spectate') {
        menuState.spectating = true;
      }
      postNUI('playerAction', { targetId: p.id, action: act, extra, payload });
      if (act === 'spectate') {
        renderMenu();
      }
    };
    const isSelf = myServerId !== null && Number(p.id) === Number(myServerId);
    const items = [];
    if (menuState.spectating) {
      items.push({ icon: 'eyeOff', label: '退出当前观战 (Stop Spectate)', danger: true, run: () => stopSpectateNow() });
    }
    if (!isSelf) {
      if (hasPerm('players:view')) {
        items.push({ icon: 'mapPin', label: '传送到该玩家 (Go To)', run: () => exec('goto') });
      }
      if (hasPerm('players:edit')) {
        items.push({ icon: 'magnet', label: '召唤到身边 (Bring)', run: () => exec('bring') });
      }
      if (hasPerm('players:view') && !menuState.spectating) {
        items.push({ icon: 'eye', label: '观战该玩家 (Spectate)', run: () => exec('spectate') });
      }
    }
    if (hasPerm('players:view')) {
      items.push(
        { icon: 'copy', label: '快速复制坐标 (XYZ)', run: () => postNUI('copyPlayerCoords', { targetId: p.id, withHeading: false }) },
        { icon: 'copy', label: '快速复制坐标 (XYZH)', run: () => postNUI('copyPlayerCoords', { targetId: p.id, withHeading: true }) }
      );
    }
    if (menuCaps.money && hasPerm('players:edit')) {
      items.push({ icon: 'wallet', label: '资金与账户管理', arrow: true, wide: 'menu', menu: 'playerMoney', run: () => pushMenu('playerMoney') });
    }
    if (menuCaps.items && hasPerm('players:inventory')) {
      items.push({ icon: 'pkg', label: '背包物品管理', arrow: true, wide: 'menu', menu: 'playerItems', run: () => pushMenu('playerItems') });
    }
    if (hasPerm('players:edit')) {
      items.push({
        icon: 'car',
        label: '给予车辆 (Give Vehicle)',
        arrow: true,
        run: async () => {
          const modelRaw = await openPrompt({
            title: `给予车辆 - ${p.name || ('ID ' + p.id)}`,
            desc: '输入载具模型名（Spawn Name），将直接存入该玩家车库',
            placeholder: '例如 adder / sultan2 / police'
          });
          if (!modelRaw) return;
          const model = String(modelRaw).trim();
          if (!model) return;
          const plateRaw = await openPrompt({
            title: `给予车辆 (${model})`,
            desc: '车牌号可选，留空则由系统自动生成',
            placeholder: '留空自动生成，最多 8 位',
            defaultValue: ''
          });
          if (plateRaw === null) return;
          const plate = String(plateRaw).replace(/[^0-9A-Za-z]/g, '').slice(0, 8);
          postNUI('playerAction', { targetId: p.id, action: 'give_vehicle', payload: { model, plate } });
        }
      });
    }
    if (hasPerm('players:edit')) {
      items.push({ icon: 'user', label: '角色与载具控制', arrow: true, wide: 'menu', menu: 'playerCharVeh', run: () => pushMenu('playerCharVeh') });
    }
    if ((menuCaps.wechat || menuCaps.welcome || menuCaps.status) && hasPerm('players:edit')) {
      items.push({ icon: 'sparkles', label: '框架扩展功能', arrow: true, wide: 'menu', menu: 'playerExt', run: () => pushMenu('playerExt') });
    }
    if (hasPerm(['players:ban', 'players:warn'])) {
      items.push({ icon: 'alert', label: '发送管理员警告 (Warn)', arrow: true, danger: true, run: () => exec('warn', `警告玩家 ${p.name}`) });
    }
    if (hasPerm('players:kick')) {
      items.push({ icon: 'logOut', label: '踢出服务器 (Kick)', arrow: true, danger: true, run: () => exec('kick', `踢出玩家 ${p.name}`) });
    }
    if (hasPerm('players:ban')) {
      items.push(
        {
          icon: 'ban',
          label: '临时封禁玩家 (Temp Ban)',
          arrow: true,
          danger: true,
          run: async () => {
            const minsRaw = await openPrompt({
              title: `临时封禁 ${p.name}`,
              desc: '选择或输入封禁时长（单位：分钟）',
              defaultValue: '60',
              placeholder: '输入分钟数...',
              chips: [
                { label: '10 分钟', value: '10' },
                { label: '1 小时', value: '60' },
                { label: '1 天', value: '1440' },
                { label: '3 天', value: '4320' },
                { label: '15 天', value: '21600' },
                { label: '30 天', value: '43200' }
              ]
            });
            const mins = parseInt(minsRaw || '', 10);
            if (!mins || mins <= 0) return;
            const reason = await openPrompt({
              title: `临时封禁 ${p.name} (${mins} 分钟)`,
              desc: '请输入封禁原因',
              defaultValue: '违反服务器规定',
              placeholder: '请输入原因...'
            });
            if (!reason) return;
            postNUI('playerAction', { targetId: p.id, action: 'tempban', extra: reason, durationMinutes: mins });
          }
        },
        { icon: 'ban', label: '永久封禁玩家 (Ban)', arrow: true, danger: true, run: () => exec('ban', `封禁玩家 ${p.name}`) }
      );
    }
    return {
      breadcrumb: `在线玩家 › [${p.id}] ${p.name || ''}`,
      items
    };
  }

  if (id === 'playerMoney') {
    const p = selectedPlayer;
    if (!p || !menuCaps.money || !hasPerm('players:edit')) {
      return { breadcrumb: '资金与账户管理', items: [] };
    }
    const promptMoney = async (act, title, isAccount = false) => {
      let account = '';
      if (isAccount) {
        const accList = Array.isArray(menuCaps.accounts) ? menuCaps.accounts : [];
        if (accList.length === 0) return;
        account = await openPrompt({
          title: `${title} - 选择账户`,
          desc: '请选择或输入账户标识',
          defaultValue: accList[0].id,
          placeholder: '如 bank',
          chips: accList.map((a) => ({ label: a.label, value: a.id }))
        });
        if (!account) return;
      }
      const amtRaw = await openPrompt({
        title: `${title}${account ? ` (${account})` : ''}`,
        desc: `目标玩家: [${p.id}] ${p.name || ''}`,
        defaultValue: '1000',
        placeholder: '输入金额...',
        chips: [
          { label: '1,000', value: '1000' },
          { label: '5,000', value: '5000' },
          { label: '10,000', value: '10000' },
          { label: '50,000', value: '50000' },
          { label: '100,000', value: '100000' }
        ]
      });
      const amount = Number(amtRaw);
      if (!amount || amount <= 0) return;
      const payload = isAccount ? { account, amount } : { amount };
      postNUI('playerAction', { targetId: p.id, action: act, payload });
    };
    return {
      breadcrumb: `[${p.id}] ${p.name || ''} › 资金与账户管理`,
      items: [
        { icon: 'plus', label: '给予游戏币 (Give Money)', arrow: true, run: () => promptMoney('give_money', '给予游戏币', false) },
        { icon: 'trash', label: '扣除游戏币 (Take Money)', arrow: true, danger: true, run: () => promptMoney('take_money', '扣除游戏币', false) },
        { icon: 'wallet', label: '给予指定账户 (Give Account)', arrow: true, run: () => promptMoney('give_account', '给予指定账户', true) },
        { icon: 'wallet', label: '扣除指定账户 (Take Account)', arrow: true, danger: true, run: () => promptMoney('take_account', '扣除指定账户', true) }
      ]
    };
  }

  if (id === 'playerItems') {
    const p = selectedPlayer;
    if (!p || !menuCaps.items || !hasPerm('players:inventory')) {
      return { breadcrumb: '背包物品管理', items: [] };
    }
    const promptItem = async (act, title) => {
      const item = await openPrompt({
        title: `${title} - 物品 ID`,
        desc: `目标玩家: [${p.id}] ${p.name || ''}`,
        placeholder: '输入物品 Spawn Name，如 bread, water'
      });
      if (!item) return;
      const amtRaw = await openPrompt({
        title: `${title} (${item})`,
        desc: '输入数量',
        defaultValue: '1',
        placeholder: '1',
        chips: [
          { label: '1', value: '1' },
          { label: '5', value: '5' },
          { label: '10', value: '10' },
          { label: '50', value: '50' }
        ]
      });
      const amount = parseInt(amtRaw || '', 10);
      if (!amount || amount <= 0) return;
      postNUI('playerAction', { targetId: p.id, action: act, payload: { item, amount } });
    };
    return {
      breadcrumb: `[${p.id}] ${p.name || ''} › 背包物品管理`,
      items: [
        { icon: 'plus', label: '给予物品 (Give Item)', arrow: true, run: () => promptItem('give_item', '给予物品') },
        { icon: 'trash', label: '扣除物品 (Take Item)', arrow: true, danger: true, run: () => promptItem('take_item', '扣除物品') }
      ]
    };
  }

  if (id === 'playerCharVeh') {
    const p = selectedPlayer;
    if (!p || !hasPerm('players:edit')) {
      return { breadcrumb: '角色与载具控制', items: [] };
    }
    const send = (act) => postNUI('playerAction', { targetId: p.id, action: act });
    return {
      breadcrumb: `[${p.id}] ${p.name || ''} › 角色与载具控制`,
      items: [
        { icon: 'heart', label: '复活玩家 (Revive)', run: () => send('revive') },
        { icon: 'heart', label: '治疗满血 (Heal)', run: () => send('heal') },
        { icon: 'shield', label: '补满护甲 (Armor)', run: () => send('armor') },
        { icon: 'snowflake', label: '冻结玩家 (Freeze)', run: () => send('freeze') },
        { icon: 'snowflake', label: '解除冻结 (Unfreeze)', run: () => send('unfreeze') },
        { icon: 'shield', label: '开启无敌 (Godmode)', run: () => send('godmode') },
        { icon: 'shield', label: '取消无敌 (Ungodmode)', run: () => send('ungodmode') },
        { icon: 'skull', label: '杀死角色 (Kill)', danger: true, run: () => send('kill') },
        { icon: 'wrench', label: '修复当前载具 (Repair Vehicle)', run: () => send('repair_vehicle') },
        { icon: 'flame', label: '引爆当前载具 (Explode Vehicle)', danger: true, run: () => send('explode_vehicle') },
        { icon: 'trash', label: '删除当前载具 (Delete Vehicle)', danger: true, run: () => send('delete_vehicle') }
      ]
    };
  }

  if (id === 'playerExt') {
    const p = selectedPlayer;
    if (!p || !hasPerm('players:edit')) {
      return { breadcrumb: '框架扩展功能', items: [] };
    }
    const send = (act, payload = {}) => postNUI('playerAction', { targetId: p.id, action: act, payload });
    const promptStatus = async (statusKey, label) => {
      const valRaw = await openPrompt({
        title: `设置${label}`,
        desc: `目标玩家: [${p.id}] ${p.name || ''} (0 - 100)`,
        defaultValue: statusKey === 'stress' ? '0' : '100',
        placeholder: '0 - 100',
        chips: [
          { label: '0%', value: '0' },
          { label: '50%', value: '50' },
          { label: '100%', value: '100' }
        ]
      });
      if (valRaw === null || valRaw === '') return;
      const value = Math.max(0, Math.min(100, Number(valRaw)));
      if (Number.isNaN(value)) return;
      send('set_status', { status: statusKey, value });
    };
    const items = [];
    if (menuCaps.wechat) {
      items.push(
        { icon: 'sparkles', label: '跳过微信绑定', run: () => send('skip_wechat') },
        { icon: 'trash', label: '清除微信绑定', danger: true, run: () => send('clear_wechat') }
      );
    }
    if (menuCaps.welcome) {
      items.push(
        { icon: 'sparkles', label: '跳过新手教程', run: () => send('skip_tut') },
        { icon: 'alert', label: '强制教程 (forcetut)', run: () => send('force_tut', { clip: 1 }) },
        { icon: 'rotateCw', label: '重置新手教程', run: () => send('reset_tut') }
      );
    }
    if (menuCaps.status) {
      items.push(
        { icon: 'heart', label: '补满饥渴 (100%)', run: () => { send('set_status', { status: 'hunger', value: 100 }); send('set_status', { status: 'thirst', value: 100 }); } },
        { icon: 'wind', label: '清空压力 (0%)', run: () => send('set_status', { status: 'stress', value: 0 }) },
        { icon: 'sliders', label: '调整饥饿值', arrow: true, run: () => promptStatus('hunger', '饥饿值') },
        { icon: 'sliders', label: '调整口渴值', arrow: true, run: () => promptStatus('thirst', '口渴值') },
        { icon: 'sliders', label: '调整压力值', arrow: true, run: () => promptStatus('stress', '压力值') }
      );
    }
    return {
      breadcrumb: `[${p.id}] ${p.name || ''} › 框架扩展功能`,
      items
    };
  }

  if (id === 'playerOpts') {
    const items = [
      { icon: 'wind', label: 'NoClip 自由飞行（Insert）', toggle: 'noclip', run: () => toggleSelf('noclip') },
      { icon: 'shield', label: '神仙模式 (无敌)', toggle: 'godmode', run: () => toggleSelf('godmode') },
      { icon: 'zap', label: '无限体力', toggle: 'unlimitedStamina', run: () => toggleSelf('unlimitedStamina') },
      { icon: 'navigation', label: '快速奔跑', toggle: 'fastRun', run: () => toggleSelf('fastRun') },
      { icon: 'droplet', label: '快速游泳', toggle: 'fastSwim', run: () => toggleSelf('fastSwim') },
      { icon: 'zap', label: '超级跳', toggle: 'superjump', run: () => toggleSelf('superjump') },
      { icon: 'shieldAlert', label: '永不摔倒 (防布娃娃)', toggle: 'noRagdoll', run: () => toggleSelf('noRagdoll') },
      { icon: 'lock', label: '永不被通缉', toggle: 'neverWanted', run: () => toggleSelf('neverWanted') },
      { icon: 'eyeOff', label: 'AI 忽略玩家', toggle: 'everyoneIgnores', run: () => toggleSelf('everyoneIgnores') },
      { icon: 'shield', label: '防甩飞 / 留在载具内', toggle: 'stayInVehicle', run: () => toggleSelf('stayInVehicle') },
      { icon: 'eyeOff', label: '隐身模式', toggle: 'invisible', run: () => toggleSelf('invisible') },
      { icon: 'tag', label: '显示头顶玩家 ID', toggle: 'showIds', run: () => toggleSelf('showIds') },
      { icon: 'heart', label: '治疗满血', run: () => postNUI('selfAction', { action: 'heal' }) },
      { icon: 'shield', label: '补满护甲', run: () => postNUI('selfAction', { action: 'armour' }) },
      { icon: 'sparkles', label: '清洁人物外观', run: () => postNUI('selfAction', { action: 'cleanPlayer' }) },
      { icon: 'mapPin', label: '传送到地图标记点', run: () => postNUI('selfAction', { action: 'tpWaypoint' }) },
      {
        icon: 'compass',
        label: '自定义坐标传送',
        arrow: true,
        run: async () => {
          const raw = await openPrompt({
            title: '坐标传送',
            desc: '输入坐标 X, Y, Z（支持空格或逗号分隔）',
            placeholder: '例如: -269.4, -955.3, 31.2'
          });
          if (!raw) return;
          const parts = raw.split(/[\s,]+/).map(Number).filter((n) => !Number.isNaN(n));
          if (parts.length < 3) return;
          postNUI('selfAction', { action: 'tpCoords', x: parts[0], y: parts[1], z: parts[2] });
        }
      },
      { icon: 'copy', label: '快速复制自身坐标 (XYZ)', run: () => postNUI('selfAction', { action: 'copyCoords', withHeading: false }) },
      { icon: 'copy', label: '快速复制自身坐标 (XYZH)', run: () => postNUI('selfAction', { action: 'copyCoords', withHeading: true }) }
    ];
    if (menuState.spectating) {
      items.push({
        icon: 'eye',
        label: '退出当前观战',
        danger: true,
        run: () => {
          menuState.spectating = false;
          postNUI('selfAction', { action: 'stopSpectate' });
          renderMenu();
        }
      });
    }
    return { breadcrumb: '主菜单 › 玩家相关选项', items };
  }

  if (id === 'vehicleOpts') {
    const items = [
      {
        icon: 'plus',
        label: '刷出载具 (Spawn Vehicle)',
        arrow: true,
        run: async () => {
          const model = await openPrompt({
            title: '刷出载具',
            desc: '输入载具 Spawn Code 或点击常用预设',
            placeholder: '如 adder, sultan, oppressor2',
            chips: ['adder', 'sultan', 'kuruma', 'oppressor2', 'bati', 'police']
          });
          if (!model) return;
          const res = await postNUI('selfAction', { action: 'spawnVehicle', model });
          if (res && typeof res.inVehicle === 'boolean') {
            menuState.inVehicle = res.inVehicle;
            renderMenu();
          }
        }
      },
      {
        icon: 'car',
        label: '已保存载具 (Saved Vehicles)',
        arrow: true,
        run: async () => {
          await refreshSavedVehicles();
          pushMenu('savedVehicles');
        }
      }
    ];
    if (menuState.inVehicle) {
      items.push({ icon: 'wrench', label: '载具改装 (Vehicle Mods)', arrow: true, run: () => openVehModsMenu() });
    }
    items.push({
      icon: 'navigation',
      label: '传送到最近载具',
      run: async () => {
        const res = await postNUI('selfAction', { action: 'tpNearestVehicle' });
        if (res && typeof res.inVehicle === 'boolean') {
          menuState.inVehicle = res.inVehicle;
          renderMenu();
        }
      }
    });
    if (menuState.inVehicle) {
      items.push(
        { icon: 'wrench', label: '一键修车', run: () => postNUI('selfAction', { action: 'fixVehicle' }) },
        { icon: 'droplet', label: '清洗载具', run: () => postNUI('selfAction', { action: 'washVehicle' }) },
        { icon: 'sparkles', label: '保持载具洁净', toggle: 'vehKeepClean', run: () => toggleSelf('vehKeepClean') },
        { icon: 'shield', label: '载具无敌模式', toggle: 'vehGodmode', run: () => toggleSelf('vehGodmode') },
        { icon: 'lock', label: '防爆轮胎', toggle: 'vehBulletproof', run: () => toggleSelf('vehBulletproof') },
        { icon: 'gauge', label: '性能升级满配', run: () => postNUI('selfAction', { action: 'maxTuneVehicle' }) },
        { icon: 'power', label: '切换载具引擎', run: () => postNUI('selfAction', { action: 'toggleEngine' }) },
        { icon: 'rotateCw', label: '循环切换座位', run: () => postNUI('selfAction', { action: 'cycleSeat' }) },
        { icon: 'doorOpen', label: '车门控制', arrow: true, run: () => pushMenu('vehicleDoors') },
        {
          icon: 'hash',
          label: '修改车牌文字',
          arrow: true,
          run: async () => {
            const plate = await openPrompt({
              title: '修改车牌文字',
              desc: '最多 8 个字符',
              placeholder: '例如: ZDADMIN'
            });
            if (!plate) return;
            postNUI('selfAction', { action: 'setPlate', plate });
          }
        },
        { icon: 'rotateCw', label: '载具翻正', run: () => postNUI('selfAction', { action: 'flipVehicle' }) },
        {
          icon: 'trash',
          label: '删除当前载具',
          danger: true,
          run: async () => {
            const res = await postNUI('selfAction', { action: 'deleteVehicle' });
            if (res && typeof res.inVehicle === 'boolean') {
              menuState.inVehicle = res.inVehicle;
              renderMenu();
            }
          }
        }
      );
    }
    return {
      breadcrumb: '主菜单 › 载具相关选项',
      items
    };
  }

  if (id === 'savedVehicles') {
    const items = [];
    if (menuState.inVehicle) {
      items.push({
        icon: 'plus',
        label: '保存当前载具',
        arrow: true,
        run: () => promptSaveCurrentVehicle()
      });
    }
    savedVehicles.forEach((v) => {
      const exists = v.exists !== false;
      items.push({
        icon: 'car',
        label: v.name || v.displayName || v.modelName || '未命名载具',
        sub: exists
          ? `${v.displayName || v.modelName}${v.plateText ? ' · ' + v.plateText : ''}`
          : `${v.modelName || v.model} · 模型不存在，不可刷出`,
        rightText: exists ? undefined : '模型不存在',
        disabled: !exists,
        arrow: exists,
        run: () => {
          selectedSavedVehicle = v;
          pushMenu('savedVehicleDetail');
        }
      });
    });
    return {
      breadcrumb: '载具相关选项 › 已保存载具',
      items
    };
  }

  if (id === 'savedVehicleDetail') {
    const v = selectedSavedVehicle;
    if (!v) return { breadcrumb: '已保存载具', items: [] };
    const exists = v.exists !== false;
    const items = [];
    if (exists) {
      items.push({
        icon: 'car',
        label: '刷出此载具',
        run: async () => {
          const res = await postNUI('spawnSavedVehicle', { id: v.id });
          if (res && res.inVehicle) {
            menuState.inVehicle = true;
            renderMenu();
          }
        }
      });
    } else {
      items.push({
        icon: 'ban',
        label: '刷出此载具（模型不存在，不可刷出）',
        disabled: true
      });
    }
    items.push(
      {
        icon: 'tag',
        label: '重命名',
        arrow: true,
        run: async () => {
          const newName = await openPrompt({
            title: '重命名已保存载具',
            defaultValue: v.name || '',
            placeholder: '输入新名称...'
          });
          if (!newName) return;
          const res = await postNUI('renameSavedVehicle', { id: v.id, name: newName });
          if (res && Array.isArray(res.vehicles)) {
            savedVehicles = res.vehicles;
            v.name = newName;
            renderMenu();
          }
        }
      },
      {
        icon: 'trash',
        label: '删除此保存',
        danger: true,
        run: async () => {
          const res = await postNUI('deleteSavedVehicle', { id: v.id });
          if (res && Array.isArray(res.vehicles)) {
            savedVehicles = res.vehicles;
          }
          popMenu();
        }
      }
    );
    return {
      breadcrumb: `已保存载具 › ${v.name || v.modelName}`,
      items
    };
  }

  if (id === 'vehMods') {
    if (!vehInVehicle || !vehModInfo) {
      return {
        breadcrumb: '载具相关选项 › 载具改装',
        items: [
          { icon: 'rotateCw', label: '未检测到载具（坐入后点击刷新）', run: async () => { await refreshVehModInfo(); renderMenu(); } }
        ]
      };
    }
    const items = [
      { icon: 'sliders', label: '外观与性能配件', rightText: `${(vehModInfo.slots || []).length} 项`, arrow: true, run: () => pushMenu('vehModSlots') },
      { icon: 'sliders', label: '喷漆与颜色', arrow: true, run: () => pushMenu('vehColors') },
      { icon: 'gauge', label: '轮毂与轮胎', arrow: true, run: () => pushMenu('vehWheels') },
      { icon: 'zap', label: '霓虹灯 (Neon)', arrow: true, run: () => pushMenu('vehNeon') },
      {
        icon: 'shield',
        label: '车窗贴膜',
        stepperText: (WINDOW_TINTS.find((w) => w.id === vehModInfo.windowTint) || WINDOW_TINTS[0]).label,
        step: (dir) => {
          const idx = Math.max(0, WINDOW_TINTS.findIndex((w) => w.id === vehModInfo.windowTint));
          const next = WINDOW_TINTS[(idx + dir + WINDOW_TINTS.length) % WINDOW_TINTS.length];
          applyVehMod({ action: 'setWindowTint', value: next.id });
        }
      },
      { icon: 'hash', label: '车牌样式与文字', arrow: true, run: () => pushMenu('vehPlate') },
      {
        icon: 'zap',
        label: '涡轮增压 (Turbo)',
        toggleVal: Boolean(vehModInfo.turbo),
        run: () => applyVehMod({ action: 'toggleMod', slot: 18 })
      },
      {
        icon: 'zap',
        label: '氙气大灯 (Xenon)',
        toggleVal: Boolean(vehModInfo.xenon),
        run: () => applyVehMod({ action: 'toggleMod', slot: 22 })
      },
      {
        icon: 'zap',
        label: '大灯颜色',
        stepperText: (XENON_COLORS.find((x) => x.id === vehModInfo.xenonColor) || XENON_COLORS[0]).label,
        step: (dir) => {
          const idx = Math.max(0, XENON_COLORS.findIndex((x) => x.id === vehModInfo.xenonColor));
          const next = XENON_COLORS[(idx + dir + XENON_COLORS.length) % XENON_COLORS.length];
          applyVehMod({ action: 'setXenonColor', value: next.id });
        }
      }
    ];
    if ((vehModInfo.liveryCount || 0) > 0) {
      items.push({
        icon: 'sparkles',
        label: '涂装 (Livery)',
        stepperText: `${(vehModInfo.livery || 0) + 1} / ${vehModInfo.liveryCount}`,
        step: (dir) => {
          const cnt = vehModInfo.liveryCount;
          const next = ((vehModInfo.livery || 0) + dir + cnt) % cnt;
          applyVehMod({ action: 'setLivery', value: next });
        }
      });
    }
    if ((vehModInfo.extras || []).length > 0) {
      items.push({ icon: 'plus', label: '额外配件 (Extras)', rightText: `${vehModInfo.extras.length} 项`, arrow: true, run: () => pushMenu('vehExtras') });
    }
    return { breadcrumb: '载具相关选项 › 载具改装', items };
  }

  if (id === 'vehModSlots') {
    const slots = (vehModInfo && vehModInfo.slots) || [];
    return {
      breadcrumb: '载具改装 › 外观与性能配件',
      items: slots.map((s) => {
        const cur = s.current ?? -1;
        const valText = cur < 0 ? `原厂 (0/${s.count})` : `${(s.labels && s.labels[cur]) || ('#' + (cur + 1))} (${cur + 1}/${s.count})`;
        return {
          icon: 'wrench',
          label: MOD_SLOT_NAMES[s.slot] || `配件槽 #${s.slot}`,
          stepperText: valText,
          step: (dir) => {
            const total = s.count + 1;
            const pos = (cur + 1 + dir + total) % total;
            applyVehMod({ action: 'setMod', slot: s.slot, value: pos - 1 });
          }
        };
      })
    };
  }

  if (id === 'vehColors') {
    const info = vehModInfo || {};
    const palette = paintPalette(info.maxColor);
    const maxColor = palette.length - 1;
    const paintLabel = (code) => {
      const n = Number(code);
      if (!Number.isFinite(n)) return '未设置';
      const f = palette.find((c) => c[0] === n);
      return f ? `${f[1]} (${f[0]})` : `#${n}`;
    };
    const stepPaint = (kind, cur, dir) => {
      const idx = palette.findIndex((c) => c[0] === Number(cur));
      const nextIdx = idx < 0 ? 0 : (idx + dir + palette.length) % palette.length;
      applyVehMod({ action: 'setColor', kind, value: palette[nextIdx][0] });
    };
    const askColorId = async () => {
      const kinds = [
        { label: '主色调', value: 'primary' },
        { label: '副色调', value: 'secondary' },
        { label: '珠光色', value: 'pearlescent' },
        { label: '轮毂颜色', value: 'wheelColor' },
        { label: '内饰颜色', value: 'interiorColor' },
        { label: '仪表盘颜色', value: 'dashboardColor' }
      ];
      const kind = await openPrompt({
        title: '按颜色 ID 设置 - 选择部位',
        desc: `支持游戏全部颜色（0-${maxColor}）`,
        defaultValue: 'primary',
        placeholder: '选择或输入部位标识',
        chips: kinds
      });
      if (!kind) return;
      const cur = info[kind];
      const idRaw = await openPrompt({
        title: `按颜色 ID 设置 - ${(kinds.find((k) => k.value === kind) || {}).label || kind}`,
        desc: `输入 0-${maxColor} 的颜色 ID，覆盖游戏全部颜色`,
        defaultValue: String(Number.isFinite(Number(cur)) ? Number(cur) : 0),
        placeholder: `0-${maxColor}`,
        chips: ['0', '12', '27', '42', '64', '111', '120', '145'].map((v) => ({ label: `#${v}`, value: v }))
      });
      const id = Number(String(idRaw || '').trim());
      if (!Number.isInteger(id) || id < 0 || id > maxColor) return;
      applyVehMod({ action: 'setColor', kind, value: id });
    };
    const askRgb = async (kind, title) => {
      const raw = await openPrompt({ title, desc: '输入 R, G, B (0-255)', placeholder: '例如: 56, 189, 248' });
      if (!raw) return;
      const p = raw.split(/[\s,]+/).map(Number).filter((n) => !Number.isNaN(n));
      if (p.length < 3) return;
      applyVehMod({ action: 'setCustomColor', kind, r: p[0], g: p[1], b: p[2] });
    };
    return {
      breadcrumb: '载具改装 › 喷漆与颜色',
      items: [
        { icon: 'droplet', label: '主色调 (Primary)', stepperText: paintLabel(info.primary), step: (d) => stepPaint('primary', info.primary, d) },
        { icon: 'droplet', label: '副色调 (Secondary)', stepperText: paintLabel(info.secondary), step: (d) => stepPaint('secondary', info.secondary, d) },
        { icon: 'sparkles', label: '珠光色 (Pearlescent)', stepperText: paintLabel(info.pearlescent), step: (d) => stepPaint('pearlescent', info.pearlescent, d) },
        { icon: 'gauge', label: '轮毂颜色 (Wheel)', stepperText: paintLabel(info.wheelColor), step: (d) => stepPaint('wheelColor', info.wheelColor, d) },
        { icon: 'sliders', label: '内饰颜色 (Interior)', stepperText: paintLabel(info.interiorColor), step: (d) => stepPaint('interiorColor', info.interiorColor, d) },
        { icon: 'sliders', label: '仪表盘颜色 (Dashboard)', stepperText: paintLabel(info.dashboardColor), step: (d) => stepPaint('dashboardColor', info.dashboardColor, d) },
        { icon: 'hash', label: `按颜色 ID 设置 (0-${maxColor})`, arrow: true, run: askColorId },
        { icon: 'hash', label: '自定义 RGB 主色调', arrow: true, run: () => askRgb('primary', '自定义主色调 RGB') },
        { icon: 'hash', label: '自定义 RGB 副色调', arrow: true, run: () => askRgb('secondary', '自定义副色调 RGB') },
        { icon: 'wind', label: '轮胎烟雾开关', toggleVal: Boolean(info.tireSmoke), run: () => applyVehMod({ action: 'toggleMod', slot: 20 }) },
        {
          icon: 'wind',
          label: '轮胎烟雾颜色',
          arrow: true,
          run: async () => {
            const raw = await openPrompt({ title: '轮胎烟雾颜色 RGB', desc: '输入 R, G, B (0-255)', placeholder: '例如: 255, 0, 128' });
            if (!raw) return;
            const p = raw.split(/[\s,]+/).map(Number).filter((n) => !Number.isNaN(n));
            if (p.length >= 3) applyVehMod({ action: 'setSmokeColor', r: p[0], g: p[1], b: p[2] });
          }
        }
      ]
    };
  }

  if (id === 'vehWheels') {
    const info = vehModInfo || {};
    const wtObj = WHEEL_TYPES.find((w) => w.id === info.wheelType) || WHEEL_TYPES[0];
    const items = [
      {
        icon: 'gauge',
        label: '轮毂类型',
        stepperText: wtObj.label,
        step: (dir) => {
          const idx = Math.max(0, WHEEL_TYPES.findIndex((w) => w.id === info.wheelType));
          const next = WHEEL_TYPES[(idx + dir + WHEEL_TYPES.length) % WHEEL_TYPES.length];
          applyVehMod({ action: 'setWheelType', value: next.id });
        }
      },
      {
        icon: 'gauge',
        label: '前轮样式',
        stepperText: (info.frontWheel ?? -1) < 0 ? '原厂' : `#${info.frontWheel + 1} / ${info.frontWheelCount || 0}`,
        step: (dir) => {
          const cnt = info.frontWheelCount || 0;
          if (cnt <= 0) return;
          const total = cnt + 1;
          const pos = ((info.frontWheel ?? -1) + 1 + dir + total) % total;
          applyVehMod({ action: 'setMod', slot: 23, value: pos - 1 });
        }
      }
    ];
    if ((info.backWheelCount || 0) > 0) {
      items.push({
        icon: 'gauge',
        label: '后轮样式 (摩托)',
        stepperText: (info.backWheel ?? -1) < 0 ? '原厂' : `#${info.backWheel + 1} / ${info.backWheelCount}`,
        step: (dir) => {
          const total = info.backWheelCount + 1;
          const pos = ((info.backWheel ?? -1) + 1 + dir + total) % total;
          applyVehMod({ action: 'setMod', slot: 24, value: pos - 1 });
        }
      });
    }
    items.push(
      { icon: 'tag', label: '定制轮胎文字 (Custom Tires)', toggleVal: Boolean(info.customTires), run: () => applyVehMod({ action: 'toggleCustomTires' }) },
      { icon: 'lock', label: '防爆轮胎', toggle: 'vehBulletproof', run: () => toggleSelf('vehBulletproof') }
    );
    return { breadcrumb: '载具改装 › 轮毂与轮胎', items };
  }

  if (id === 'vehNeon') {
    const n = (vehModInfo && vehModInfo.neon) || [false, false, false, false];
    const nc = (vehModInfo && vehModInfo.neonColor) || [255, 255, 255];
    const curIdx = NEON_COLORS.findIndex((c) => c.r === nc[0] && c.g === nc[1] && c.b === nc[2]);
    return {
      breadcrumb: '载具改装 › 霓虹灯 (Neon)',
      items: [
        { icon: 'zap', label: '全部开启 / 关闭', run: () => applyVehMod({ action: 'toggleNeon', index: -1 }) },
        { icon: 'zap', label: '左侧霓虹灯 (Left)', toggleVal: Boolean(n[0]), run: () => applyVehMod({ action: 'toggleNeon', index: 0 }) },
        { icon: 'zap', label: '右侧霓虹灯 (Right)', toggleVal: Boolean(n[1]), run: () => applyVehMod({ action: 'toggleNeon', index: 1 }) },
        { icon: 'zap', label: '前侧霓虹灯 (Front)', toggleVal: Boolean(n[2]), run: () => applyVehMod({ action: 'toggleNeon', index: 2 }) },
        { icon: 'zap', label: '后侧霓虹灯 (Back)', toggleVal: Boolean(n[3]), run: () => applyVehMod({ action: 'toggleNeon', index: 3 }) },
        {
          icon: 'sparkles',
          label: '霓虹灯颜色',
          stepperText: curIdx >= 0 ? NEON_COLORS[curIdx].label : `${nc[0]},${nc[1]},${nc[2]}`,
          step: (dir) => {
            const base = curIdx < 0 ? 0 : curIdx;
            const next = NEON_COLORS[(base + dir + NEON_COLORS.length) % NEON_COLORS.length];
            applyVehMod({ action: 'setNeonColor', r: next.r, g: next.g, b: next.b });
          }
        }
      ]
    };
  }

  if (id === 'vehPlate') {
    const info = vehModInfo || {};
    const pt = PLATE_TYPES.find((p) => p.id === info.plateIndex) || PLATE_TYPES[0];
    return {
      breadcrumb: '载具改装 › 车牌样式与文字',
      items: [
        {
          icon: 'hash',
          label: '车牌底板样式',
          stepperText: pt.label,
          step: (dir) => {
            const idx = Math.max(0, PLATE_TYPES.findIndex((p) => p.id === info.plateIndex));
            const next = PLATE_TYPES[(idx + dir + PLATE_TYPES.length) % PLATE_TYPES.length];
            applyVehMod({ action: 'setPlateIndex', value: next.id });
          }
        },
        {
          icon: 'hash',
          label: '修改车牌文字',
          rightText: (info.plateText || '').trim(),
          arrow: true,
          run: async () => {
            const plate = await openPrompt({ title: '修改车牌文字', desc: '最多 8 个字符', defaultValue: (info.plateText || '').trim() });
            if (!plate) return;
            await postNUI('selfAction', { action: 'setPlate', plate });
            await refreshVehModInfo();
            renderMenu();
          }
        }
      ]
    };
  }

  if (id === 'vehExtras') {
    const extras = (vehModInfo && vehModInfo.extras) || [];
    return {
      breadcrumb: '载具改装 › 额外配件 (Extras)',
      items: extras.map((ex) => ({
        icon: 'plus',
        label: `额外配件 #${ex.id}`,
        toggleVal: Boolean(ex.on),
        run: () => applyVehMod({ action: 'toggleExtra', id: ex.id })
      }))
    };
  }

  if (id === 'vehicleDoors') {
    return {
      breadcrumb: '载具相关选项 › 车门控制',
      items: [
        { icon: 'doorOpen', label: '全部车门开 / 关', run: () => postNUI('selfAction', { action: 'toggleDoor', door: -1 }) },
        { icon: 'doorOpen', label: '切换引擎盖 (Hood)', run: () => postNUI('selfAction', { action: 'toggleDoor', door: 4 }) },
        { icon: 'doorOpen', label: '切换后备箱 (Trunk)', run: () => postNUI('selfAction', { action: 'toggleDoor', door: 5 }) },
        { icon: 'doorOpen', label: '切换主驾驶门 (Front Left)', run: () => postNUI('selfAction', { action: 'toggleDoor', door: 0 }) },
        { icon: 'doorOpen', label: '切换副驾驶门 (Front Right)', run: () => postNUI('selfAction', { action: 'toggleDoor', door: 1 }) }
      ]
    };
  }

  if (id === 'worldTime') {
    if (!menuCaps.time) {
      return { breadcrumb: '主菜单 › 世界环境选项', items: [] };
    }
    const info = menuCaps.timeInfo || {};
    const weatherTypes = Array.isArray(menuCaps.weatherTypes) ? menuCaps.weatherTypes : [];
    const pad = (n) => String(n).padStart(2, '0');
    let hour = Number(info.hour);
    let minute = Number(info.minute);
    if (!Number.isFinite(hour)) hour = 0;
    if (!Number.isFinite(minute)) minute = 0;
    hour = ((Math.floor(hour) % 24) + 24) % 24;
    minute = ((Math.floor(minute) % 60) + 60) % 60;
    let weather = String(info.weather || (weatherTypes[0] && weatherTypes[0].id) || '').toLowerCase();
    const weatherLabel = (wid) => {
      const hit = weatherTypes.find((w) => w.id === String(wid || '').toLowerCase());
      return hit ? hit.label : (wid || '未知');
    };
    const pushTime = () => {
      postNUI('worldAction', { action: 'setWorldTime', payload: { hour, minute } });
      menuCaps.timeInfo = { ...(menuCaps.timeInfo || {}), hour, minute };
      renderMenu();
    };
    const stepHour = (dir) => {
      hour = (hour + dir + 24) % 24;
      pushTime();
    };
    const stepMinute = (dir) => {
      minute = ((Math.round(minute / 5) * 5 + dir * 5) % 60 + 60) % 60;
      pushTime();
    };
    const stepWeather = (dir) => {
      if (weatherTypes.length === 0) return;
      let idx = weatherTypes.findIndex((w) => w.id === weather);
      if (idx < 0) idx = 0;
      const next = weatherTypes[(idx + dir + weatherTypes.length) % weatherTypes.length];
      weather = next.id;
      postNUI('worldAction', { action: 'setWorldWeather', payload: { weather } });
      menuCaps.timeInfo = { ...(menuCaps.timeInfo || {}), weather };
      renderMenu();
    };
    const items = [
      { icon: 'clock', label: '小时', stepperText: `${pad(hour)} 时`, step: stepHour },
      { icon: 'clock', label: '分钟', stepperText: `${pad(minute)} 分`, step: stepMinute }
    ];
    if (weatherTypes.length > 0) {
      items.push({ icon: 'cloud', label: '天气', stepperText: weatherLabel(weather), step: stepWeather });
    }
    return {
      breadcrumb: '主菜单 › 世界环境选项',
      items
    };
  }

  if (id === 'miscOpts') {
    const items = [];
    if (hasPerm(['settings:edit', 'server:chat'])) {
      items.push({
        icon: 'megaphone',
        label: '发送全服公告',
        arrow: true,
        run: async () => {
          const msg = await openPrompt({
            title: '发送全服公告',
            desc: '所有在线玩家屏幕上方将显示横幅提示',
            placeholder: '输入全服通知内容...'
          });
          if (!msg) return;
          postNUI('worldAction', { action: 'announce', message: msg });
        }
      });
    }
    if (hasPerm('players:edit')) {
      items.push({ icon: 'heart', label: '全服玩家回血', run: () => postNUI('worldAction', { action: 'healAll' }) });
    }
    if (menuCaps.money && hasPerm('players:edit')) {
      const promptGiveAllMoney = async (account) => {
        const amtRaw = await openPrompt({
          title: account ? `全服发放账户 (${account})` : '全服发放游戏币',
          desc: '将向全部在线玩家发放，请核对数额后确认',
          defaultValue: '1000',
          placeholder: '输入每位玩家的发放金额...',
          chips: [
            { label: '1,000', value: '1000' },
            { label: '5,000', value: '5000' },
            { label: '10,000', value: '10000' },
            { label: '50,000', value: '50000' },
            { label: '100,000', value: '100000' }
          ]
        });
        const amount = Math.floor(Number(amtRaw));
        if (!amount || amount <= 0) return;
        const payload = account ? { account, amount } : { amount };
        postNUI('worldAction', { action: account ? 'giveAllAccount' : 'giveAllMoney', payload });
      };
      items.push({
        icon: 'plus',
        label: '全服发放游戏币',
        sub: '向全部在线玩家发放现金',
        arrow: true,
        run: () => promptGiveAllMoney('')
      });
      const accList = Array.isArray(menuCaps.accounts) ? menuCaps.accounts : [];
      if (accList.length > 0) {
        items.push({
          icon: 'wallet',
          label: '全服发放指定账户',
          sub: '银行 / 黑钱 / 加密货币等账户资金',
          arrow: true,
          run: async () => {
            const account = await openPrompt({
              title: '全服发放指定账户 - 选择账户',
              desc: '将向全部在线玩家发放所选账户的资金',
              defaultValue: accList[0].id,
              placeholder: '如 bank',
              chips: accList.map((a) => ({ label: a.label, value: a.id }))
            });
            if (!account) return;
            await promptGiveAllMoney(account);
          }
        });
      }
    }
    if (menuCaps.items && hasPerm('players:inventory')) {
      items.push({
        icon: 'pkg',
        label: '全服发放物品',
        sub: '向全部在线玩家发放背包物品',
        arrow: true,
        run: async () => {
          const item = await openPrompt({
            title: '全服发放物品 - 物品 ID',
            desc: '将向全部在线玩家发放该物品',
            placeholder: '输入物品 Spawn Name，如 bread, water'
          });
          if (!item) return;
          const amtRaw = await openPrompt({
            title: `全服发放物品 (${item})`,
            desc: '输入每位玩家获得的数量',
            defaultValue: '1',
            placeholder: '1',
            chips: [
              { label: '1', value: '1' },
              { label: '5', value: '5' },
              { label: '10', value: '10' },
              { label: '50', value: '50' }
            ]
          });
          const amount = parseInt(amtRaw || '', 10);
          if (!amount || amount <= 0) return;
          postNUI('worldAction', { action: 'giveAllItem', payload: { item, amount } });
        }
      });
    }
    if (hasPerm(['players:edit', 'settings:edit'])) {
      items.push({
        icon: 'trash',
        label: '清理附近载具与 NPC',
        arrow: true,
        run: async () => {
          const radiusRaw = await openPrompt({
            title: '清理附近载具与 NPC',
            desc: '输入清理半径（米），默认 100 米',
            defaultValue: '100',
            placeholder: '100',
            chips: [
              { label: '25 米', value: '25' },
              { label: '50 米', value: '50' },
              { label: '100 米', value: '100' },
              { label: '200 米', value: '200' },
              { label: '500 米', value: '500' }
            ]
          });
          const r = Number(radiusRaw);
          if (!r || r <= 0) return;
          postNUI('worldAction', { action: 'clearArea', radius: r });
        }
      });
    }
    items.push(
      { icon: 'copy', label: '复制当前坐标 (XYZ)', run: () => postNUI('selfAction', { action: 'copyCoords', withHeading: false }) },
      { icon: 'copy', label: '复制当前坐标 (XYZH)', run: () => postNUI('selfAction', { action: 'copyCoords', withHeading: true }) }
    );
    if (hasPerm('players:edit')) {
      items.push(
        { icon: 'compass', label: '显示实时坐标 HUD', toggle: 'showCoords', run: () => toggleSelf('showCoords') },
        { icon: 'moon', label: '夜视仪模式', toggle: 'nightVision', run: () => toggleSelf('nightVision') },
        { icon: 'flame', label: '热成像模式', toggle: 'thermalVision', run: () => toggleSelf('thermalVision') },
        { icon: 'sliders', label: '右侧显示菜单', toggle: 'menuRight', run: () => toggleSelf('menuRight') }
      );
    }
    return {
      breadcrumb: '主菜单 › 其他功能选项',
      items
    };
  }

  return { breadcrumb: '主菜单', items: [] };
}

function renderMenu() {
  const node = currentNode();
  const spec = getMenuSpec(node.id);
  breadcrumbEl.textContent = spec.breadcrumb;
  searchWrapEl.classList.toggle('hidden', !spec.showSearch);

  const items = spec.items || [];
  if (items.length === 0) {
    node.selectedIndex = 0;
    counterEl.textContent = '0 / 0';
    menuListEl.innerHTML = `<div class="vm-empty">${node.id === 'players' ? '没有匹配的在线玩家' : '暂无可用选项'}</div>`;
    return;
  }
  if (node.selectedIndex >= items.length) node.selectedIndex = items.length - 1;
  if (node.selectedIndex < 0) node.selectedIndex = 0;
  counterEl.textContent = `${node.selectedIndex + 1} / ${items.length}`;

  menuListEl.innerHTML = '';
  items.forEach((item, idx) => {
    const btn = document.createElement('button');
    btn.className = 'vm-item' + (item.danger ? ' danger' : '') + (item.disabled ? ' disabled' : '') + (idx === node.selectedIndex ? ' selected' : '');
    let rightHtml = '';
    if (item.toggle) {
      const on = Boolean(menuState[item.toggle]);
      rightHtml = `<span class="vm-pill ${on ? 'on' : ''}">${on ? 'ON' : 'OFF'}</span>`;
    } else if (item.toggleVal !== undefined) {
      const on = Boolean(item.toggleVal);
      rightHtml = `<span class="vm-pill ${on ? 'on' : ''}">${on ? 'ON' : 'OFF'}</span>`;
    } else if (item.stepperText !== undefined) {
      rightHtml = `<span class="vm-stepper"><span class="vm-step-btn" data-step="-1">‹</span><span class="vm-step-val">${escapeHtml(item.stepperText)}</span><span class="vm-step-btn" data-step="1">›</span></span>`;
    } else if (item.rightText && item.arrow) {
      rightHtml = `<span class="vm-pill">${escapeHtml(item.rightText)} ${lucideSvg('chevronRight')}</span>`;
    } else if (item.arrow) {
      rightHtml = `<span class="vm-pill arrow">${lucideSvg('chevronRight')}</span>`;
    }

    const iconHtml = item.badgeText ? escapeHtml(item.badgeText) : lucideSvg(item.icon);
    btn.innerHTML = `
      <div class="vm-item-left">
        <span class="vm-item-icon">${iconHtml}</span>
        <div style="min-width:0">
          <div class="vm-item-label">${escapeHtml(item.label)}</div>
          ${item.sub ? `<div class="vm-item-sub">${escapeHtml(item.sub)}</div>` : ''}
        </div>
      </div>
      ${rightHtml}
    `;
    btn.addEventListener('click', (e) => {
      node.selectedIndex = idx;
      updateSelection(items.length);
      const stepEl = e.target && e.target.closest ? e.target.closest('.vm-step-btn') : null;
      if (stepEl && item.step) {
        item.step(Number(stepEl.dataset.step) || 1);
        return;
      }
      if (item.run) item.run();
      else if (item.step) item.step(1);
    });
    menuListEl.appendChild(btn);
  });
  updateSelection(items.length);
}

function updateSelection(total) {
  const node = currentNode();
  counterEl.textContent = total > 0 ? `${node.selectedIndex + 1} / ${total}` : '0 / 0';
  const els = menuListEl.querySelectorAll('.vm-item');
  els.forEach((el, i) => {
    const active = i === node.selectedIndex;
    el.classList.toggle('selected', active);
    if (active) el.scrollIntoView({ block: 'nearest' });
  });
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

// ──────────────────────────────────────────────────────────
// 宽屏在线玩家总览（Tab 切换，自动启用鼠标）
// ──────────────────────────────────────────────────────────
function rosterInitial(name) {
  const s = String(name || '').trim();
  return s ? s.charAt(0).toUpperCase() : '#';
}

function rosterHealthPercent(p) {
  const max = Number(p && p.max_health) > 0 ? Number(p.max_health) : 200;
  const hp = Number(p && p.health) || 0;
  return Math.max(0, Math.min(100, Math.round((hp / max) * 100)));
}

function rosterPingClass(ping) {
  const v = Number(ping) || 0;
  if (v <= 60) return 'good';
  if (v <= 130) return 'ok';
  return 'bad';
}

function rosterClock() {
  const d = new Date();
  const pad = (n) => String(n).padStart(2, '0');
  return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
}

function rosterMatches(p, q) {
  if (!q) return true;
  return String(p.id).includes(q) || String(p.name || '').toLowerCase().includes(q);
}

function renderRoster() {
  if (!rosterGrid) return;
  const q = String(rosterQuery || '').toLowerCase().trim();
  const all = cachedPlayers || [];
  const list = all.filter((p) => rosterMatches(p, q));
  rosterGrid.innerHTML = '';
  if (list.length === 0) {
    const empty = document.createElement('div');
    empty.className = 'roster-empty';
    empty.textContent = q ? '没有匹配的在线玩家' : '当前没有在线玩家';
    rosterGrid.appendChild(empty);
  } else {
    for (const p of list) {
      const isSelf = myServerId !== null && Number(p.id) === Number(myServerId);
      const hp = rosterHealthPercent(p);
      const card = document.createElement('button');
      card.type = 'button';
      card.className = 'roster-card' + (isSelf ? ' me' : '') + (hp <= 25 ? ' critical' : '');
      card.dataset.rosterPlayer = String(p.id);
      card.innerHTML = `
        <div class="roster-card-top">
          <span class="roster-avatar">${escapeHtml(rosterInitial(p.name))}</span>
          <span class="roster-ident">
            <span class="roster-name"><span class="roster-name-text">${escapeHtml(p.name || `ID ${p.id}`)}</span>${isSelf ? '<span class="roster-self">我</span>' : ''}</span>
            <span class="roster-meta">
              <span class="roster-id">#${escapeHtml(p.id)}</span>
              <span class="roster-ping ${rosterPingClass(p.ping)}">${Number(p.ping) || 0} ms</span>
            </span>
          </span>
          <span class="roster-card-arrow">${lucideSvg('chevronRight')}</span>
        </div>
        <div class="roster-card-bottom">
          ${p.inVehicle ? `<span class="roster-badge">${lucideSvg('car')}驾车中</span>` : '<span class="roster-badge ghost">步行</span>'}
          <span class="roster-hp-wrap" data-tip="生命值 ${hp}%">
            <span class="roster-hp${hp <= 25 ? ' low' : ''}"><i style="width:${hp}%"></i></span>
            <span class="roster-hp-text">${hp}%</span>
          </span>
        </div>
      `;
      rosterGrid.appendChild(card);
    }
  }
  if (rosterCountEl) rosterCountEl.textContent = q ? `${list.length} / ${all.length}` : String(all.length);
  if (rosterUpdatedEl) rosterUpdatedEl.textContent = `${rosterClock()} 更新`;
}

function resetRosterUI() {
  rosterOpen = false;
  rosterQuery = '';
  if (rosterSearchEl) {
    rosterSearchEl.value = '';
    rosterSearchEl.blur();
  }
  if (rosterView) rosterView.classList.add('hidden');
  closeRosterModal();
  if (panel) panel.classList.remove('roster-active');
}

function openRoster() {
  if (!panel || panel.classList.contains('hidden') || !rosterView) return;
  closeRosterModal();
  rosterOpen = true;
  rosterQuery = '';
  if (rosterSearchEl) rosterSearchEl.value = '';
  stopKeyRepeat();
  postNUI('setTyping', { typing: false });
  postNUI('toggleCursor', { set: true });
  rosterView.classList.remove('hidden');
  if (keybindHints) keybindHints.classList.add('hidden');
  panel.classList.add('roster-active');
  renderRoster();
  if (rosterSearchEl) {
    setTimeout(() => {
      if (rosterOpen && document.activeElement !== rosterSearchEl) rosterSearchEl.focus();
    }, 30);
  }
}

function exitRoster() {
  if (!rosterOpen) return;
  resetRosterUI();
  postNUI('toggleCursor', { set: false });
  if (keybindHints && panel && !panel.classList.contains('hidden')) keybindHints.classList.remove('hidden');
  if (panel) panel.focus();
  renderMenu();
}

function closeRosterModal() {
  rosterModalPlayer = null;
  rosterModalNode = 'playerActions';
  if (rosterModalSubnavEl) rosterModalSubnavEl.classList.add('hidden');
  if (rosterModalEl) rosterModalEl.classList.add('hidden');
}

function openRosterModal(player) {
  if (!player || !rosterModalEl) return;
  selectedPlayer = player;
  rosterModalPlayer = player;
  rosterModalNode = 'playerActions';
  if (rosterModalAvatarEl) rosterModalAvatarEl.textContent = rosterInitial(player.name);
  if (rosterModalNameEl) rosterModalNameEl.textContent = player.name || `ID ${player.id}`;
  if (rosterModalMetaEl) {
    rosterModalMetaEl.innerHTML = `<span class="roster-id">#${escapeHtml(player.id)}</span><span class="roster-dot">·</span><span class="roster-ping ${rosterPingClass(player.ping)}">${Number(player.ping) || 0} ms</span>${player.inVehicle ? '<span class="roster-dot">·</span><span>驾车中</span>' : ''}`;
  }
  rosterModalEl.classList.remove('hidden');
  renderRosterModalActions();
}

// 在弹窗内部渲染玩家操作（含二级菜单），所有操作都在弹窗内完成
function renderRosterModalActions() {
  const player = rosterModalPlayer;
  if (!player || !rosterModalActionsEl) return;
  const spec = getMenuSpec(rosterModalNode);
  const items = (spec.items || []).slice();
  const isRoot = rosterModalNode === 'playerActions';

  if (rosterModalSubnavEl) rosterModalSubnavEl.classList.toggle('hidden', isRoot);
  if (rosterModalSubtitleEl) rosterModalSubtitleEl.textContent = isRoot ? '' : spec.breadcrumb || '';

  rosterModalActionsEl.innerHTML = '';
  if (items.length === 0) {
    const empty = document.createElement('div');
    empty.className = 'roster-empty';
    empty.textContent = '当前没有可用的操作';
    rosterModalActionsEl.appendChild(empty);
    return;
  }
  for (const item of items) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'roster-action' + (item.danger ? ' danger' : '');
    btn.innerHTML = `
      <span class="roster-action-icon">${lucideSvg(item.icon)}</span>
      <span class="roster-action-label">${escapeHtml(item.label)}</span>
      ${item.arrow ? `<span class="roster-action-arrow">${lucideSvg('chevronRight')}</span>` : ''}
    `;
    btn.addEventListener('click', async () => {
      // 二级菜单：留在弹窗内切换到对应的操作列表
      if (item.menu) {
        rosterModalNode = item.menu;
        renderRosterModalActions();
        return;
      }
      // 兼容未标注 menu 的旧式子菜单
      if (item.wide === 'menu') {
        closeRosterModal();
        exitRoster();
        if (item.run) item.run();
        return;
      }
      try {
        if (item.run) await item.run();
        else if (item.step) item.step(1);
      } catch (err) {
        console.error('[zd_monitor] 玩家操作执行失败', err);
      }
      // 直接动作完成后保持弹窗打开，方便连续操作
    });
    rosterModalActionsEl.appendChild(btn);
  }
}

if (rosterGrid) {
  rosterGrid.addEventListener('click', (e) => {
    const card = e.target && e.target.closest ? e.target.closest('[data-roster-player]') : null;
    if (!card) return;
    const id = Number(card.dataset.rosterPlayer);
    const player = (cachedPlayers || []).find((p) => Number(p.id) === id);
    if (player) openRosterModal(player);
  });
}
if (rosterSearchEl) {
  rosterSearchEl.addEventListener('input', () => {
    rosterQuery = rosterSearchEl.value || '';
    renderRoster();
  });
}
if (rosterRefreshBtn) rosterRefreshBtn.addEventListener('click', () => postNUI('refreshPlayers'));
if (rosterBackBtn) rosterBackBtn.addEventListener('click', exitRoster);
if (rosterModalCloseBtn) rosterModalCloseBtn.addEventListener('click', closeRosterModal);
if (rosterModalBackBtn) {
  rosterModalBackBtn.addEventListener('click', () => {
    if (rosterModalNode !== 'playerActions') {
      rosterModalNode = 'playerActions';
      renderRosterModalActions();
      return;
    }
    closeRosterModal();
  });
}
if (rosterModalEl) {
  rosterModalEl.addEventListener('click', (e) => {
    if (e.target === rosterModalEl) closeRosterModal();
  });
}

window.addEventListener('message', (ev) => {
  const d = ev.data || {};
  if (d.type === 'open') {
    resetRosterUI();
    panel.classList.remove('hidden');
    panel.classList.remove('cursor-active');
    if (keybindHints) keybindHints.classList.remove('hidden');
    if (menuVersionEl && d.version) {
      menuVersionEl.textContent = 'v' + String(d.version).replace(/^v/i, '');
    }
    cachedPlayers = d.players || [];
    if (Array.isArray(d.perms)) userPerms = d.perms;
    if (d.capabilities && typeof d.capabilities === 'object') {
      menuCaps = { ...menuCaps, ...d.capabilities };
    }
    if (d.myServerId !== undefined) myServerId = d.myServerId;
    menuState = { ...menuState, ...(d.state || {}) };
    applyMenuAlignment();
    if (d.logoUrl && d.logoUrl !== lastLogoUrl && logoImg) {
      lastLogoUrl = d.logoUrl;
      logoImg.src = d.logoUrl;
    }
    renderMenu();
    panel.focus();
  } else if (d.type === 'players') {
    cachedPlayers = d.players || [];
    if (rosterOpen) renderRoster();
    // 弹窗打开时同步玩家信息；玩家已离线则直接关闭弹窗
    if (rosterModalPlayer && rosterModalEl && !rosterModalEl.classList.contains('hidden')) {
      const fresh = (cachedPlayers || []).find((p) => Number(p.id) === Number(rosterModalPlayer.id));
      if (!fresh) {
        closeRosterModal();
      } else {
        rosterModalPlayer = fresh;
        selectedPlayer = fresh;
        if (rosterModalNameEl) rosterModalNameEl.textContent = fresh.name || `ID ${fresh.id}`;
        if (rosterModalMetaEl) {
          rosterModalMetaEl.innerHTML = `<span class="roster-id">#${escapeHtml(fresh.id)}</span><span class="roster-dot">·</span><span class="roster-ping ${rosterPingClass(fresh.ping)}">${Number(fresh.ping) || 0} ms</span>${fresh.inVehicle ? '<span class="roster-dot">·</span><span>驾车中</span>' : ''}`;
        }
        renderRosterModalActions();
      }
    }
    if (currentNode().id === 'players' || currentNode().id === 'root') {
      renderMenu();
    }
  } else if (d.type === 'copyText') {
    copyTextToClipboard(d.text);
  } else if (d.type === 'announce') {
    const b = document.getElementById('announce-banner');
    document.getElementById('announce-author').textContent = '公告 · ' + (d.author || '系统');
    document.getElementById('announce-text').textContent = d.message || '';
    b.classList.remove('hidden');
    setTimeout(() => b.classList.add('hidden'), 6000);
  } else if (d.type === 'warn') {
    document.getElementById('warn-author').textContent = '操作管理员: ' + (d.author || 'Admin');
    document.getElementById('warn-reason').textContent = d.reason || '';
    document.getElementById('warn-overlay').classList.remove('hidden');
  } else if (d.type === 'openWebAdmin' && d.url) {
    if (webOverlay) webOverlay.classList.remove('hidden');
    if (!webLoaded && webFrame) {
      if (webLoading) webLoading.style.display = 'flex';
      webFrame.src = d.url;
    }
  } else if (d.type === 'showWebAdmin') {
    if (webOverlay) webOverlay.classList.remove('hidden');
  } else if (d.type === 'closeWebAdmin') {
    if (webOverlay) webOverlay.classList.add('hidden');
  } else if (d.type === 'cursorState') {
    if (panel) panel.classList.toggle('cursor-active', Boolean(d.enabled));
  } else if (d.type === 'spectateState') {
    menuState.spectating = Boolean(d.spectating);
    if (panel && !panel.classList.contains('hidden')) {
      renderMenu();
    }
  } else if (d.type === 'closeMenu') {
    resetRosterUI();
    if (panel) {
      panel.classList.add('hidden');
      panel.classList.remove('cursor-active');
    }
    if (keybindHints) keybindHints.classList.add('hidden');
  }
});

if (refreshBtn) refreshBtn.onclick = () => postNUI('refreshPlayers');
document.getElementById('warn-ack-btn').onclick = () => {
  document.getElementById('warn-overlay').classList.add('hidden');
  postNUI('ackWarn');
};

const webCloseBtn = document.getElementById('web-admin-close');
if (webCloseBtn) webCloseBtn.onclick = closeWebAdminUI;
const webReloadBtn = document.getElementById('web-admin-reload');
if (webReloadBtn) {
  webReloadBtn.onclick = () => {
    if (webFrame && webFrame.src && webFrame.src !== 'about:blank') {
      if (webLoading) webLoading.style.display = 'flex';
      webFrame.src = webFrame.src;
    }
  };
}

// vMenu 风格长按快速滚动（按住阈值 300ms，连发间隔 65ms）
const HOLD_THRESHOLD_MS = 300;
const REPEAT_INTERVAL_MS = 65;
let holdKey = null;
let holdTimer = null;
let repeatInterval = null;

function stopKeyRepeat() {
  holdKey = null;
  if (holdTimer) {
    clearTimeout(holdTimer);
    holdTimer = null;
  }
  if (repeatInterval) {
    clearInterval(repeatInterval);
    repeatInterval = null;
  }
}

function stepMenuSelection(dir) {
  if (panel.classList.contains('hidden')) return;
  const node = currentNode();
  const items = getMenuSpec(node.id).items || [];
  if (items.length === 0) return;
  node.selectedIndex = (node.selectedIndex + dir + items.length) % items.length;
  updateSelection(items.length);
}

function startKeyRepeat(key, dir) {
  if (holdKey === key) return;
  stopKeyRepeat();
  holdKey = key;
  stepMenuSelection(dir);
  holdTimer = setTimeout(() => {
    repeatInterval = setInterval(() => {
      stepMenuSelection(dir);
    }, REPEAT_INTERVAL_MS);
  }, HOLD_THRESHOLD_MS);
}

window.addEventListener('blur', stopKeyRepeat);

document.addEventListener('keyup', (e) => {
  if (e.key === holdKey) {
    stopKeyRepeat();
  }
});

// 仅使用方向键、Enter、Backspace、ESC 导航（不占用 WASD，方便边走路/开车边操作菜单）
// 空格快捷控制车门仅在「载具改装」菜单及其子菜单生效
function isVehicleModMenuNode(id) {
  const key = String(id || '');
  if (!key || key.startsWith('vehicle')) return false;
  return key.startsWith('veh');
}

document.addEventListener('keydown', (e) => {
  if (!promptOverlay.classList.contains('hidden')) return;

  if (e.key === 'Tab') {
    if (!panel || panel.classList.contains('hidden')) return;
    if (webOverlay && !webOverlay.classList.contains('hidden')) return;
    e.preventDefault();
    if (rosterOpen) exitRoster();
    else openRoster();
    return;
  }

  if (rosterOpen) {
    if (e.key === 'Escape') {
      e.preventDefault();
      if (rosterModalEl && !rosterModalEl.classList.contains('hidden')) closeRosterModal();
      else closeMenu();
    }
    return;
  }

  if (e.key === 'Escape') {
    if (webOverlay && !webOverlay.classList.contains('hidden')) {
      closeWebAdminUI();
      return;
    }
    if (!panel.classList.contains('hidden')) {
      closeMenu();
    }
    return;
  }

  if (panel.classList.contains('hidden')) return;

  // 仅在载具改装菜单内按空格快开/快关全部车门
  if (e.key === ' ' || e.code === 'Space') {
    if (isVehicleModMenuNode(currentNode().id)) {
      e.preventDefault();
      if (!e.repeat) postNUI('selfAction', { action: 'toggleDoor', door: -1 });
    }
    return;
  }

  if (e.key === 'Alt') {
    e.preventDefault();
    if (!e.repeat) {
      postNUI('toggleCursor');
    }
    return;
  }

  const isTyping = document.activeElement && ['INPUT', 'TEXTAREA'].includes(document.activeElement.tagName);
  if (isTyping) {
    if (e.key === 'ArrowDown' && document.activeElement === searchEl) {
      e.preventDefault();
      searchEl.blur();
      panel.focus();
      currentNode().selectedIndex = 0;
      renderMenu();
    } else if (e.key === 'Backspace' && document.activeElement === searchEl && searchEl.value === '') {
      e.preventDefault();
      searchEl.blur();
      panel.focus();
    }
    return;
  }

  const node = currentNode();
  const items = getMenuSpec(node.id).items || [];

  if (e.key === 'ArrowDown') {
    e.preventDefault();
    if (!e.repeat) startKeyRepeat('ArrowDown', 1);
  } else if (e.key === 'ArrowUp') {
    e.preventDefault();
    if (!e.repeat) startKeyRepeat('ArrowUp', -1);
  } else if (e.key === 'Enter') {
    e.preventDefault();
    const cur = items[node.selectedIndex];
    if (cur) {
      if (cur.run) cur.run();
      else if (cur.step) cur.step(1);
    }
  } else if (e.key === 'ArrowRight') {
    e.preventDefault();
    const cur = items[node.selectedIndex];
    if (cur && cur.step) {
      cur.step(1);
    } else if (cur && cur.run) {
      cur.run();
    }
  } else if (e.key === 'ArrowLeft') {
    e.preventDefault();
    const cur = items[node.selectedIndex];
    if (cur && cur.step) {
      cur.step(-1);
    } else {
      popMenu();
    }
  } else if (e.key === 'Backspace') {
    e.preventDefault();
    popMenu();
  } else if (e.key === '/' && node.id === 'players') {
    e.preventDefault();
    searchEl.focus();
  }
});

// ──────────────────────────────────────────────────────────
// 自实现 tooltip：原生 title 属性在 FiveM NUI（CEF）里不会渲染
// 使用 data-tip 属性，鼠标悬停 / 键盘聚焦时显示
// ──────────────────────────────────────────────────────────
(function initZDTooltip() {
  const tip = document.getElementById('zd-tooltip');
  if (!tip) return;
  let showTimer = null;
  let current = null;

  function clearTimer() {
    if (showTimer) {
      clearTimeout(showTimer);
      showTimer = null;
    }
  }

  function hide() {
    clearTimer();
    current = null;
    tip.classList.add('hidden');
  }

  function place(el) {
    const rect = el.getBoundingClientRect();
    const viewportW = window.innerWidth || 1024;
    const above = rect.top > 44;
    const left = Math.max(80, Math.min(viewportW - 80, rect.left + rect.width / 2));
    tip.style.left = Math.round(left) + 'px';
    tip.style.top = Math.round(above ? rect.top - 8 : rect.bottom + 8) + 'px';
    tip.style.transform = 'translate(-50%, ' + (above ? '-100%' : '0') + ')';
  }

  function show(el) {
    const text = el.getAttribute('data-tip');
    if (!text) return;
    tip.textContent = text;
    place(el);
    tip.classList.remove('hidden');
  }

  function tipTarget(node) {
    return node && node.closest ? node.closest('[data-tip]') : null;
  }

  document.addEventListener('mouseover', (e) => {
    const el = tipTarget(e.target);
    if (!el || el === current) return;
    current = el;
    clearTimer();
    showTimer = setTimeout(() => show(el), 120);
  });

  document.addEventListener('mouseout', (e) => {
    const el = tipTarget(e.target);
    if (!el || el !== current) return;
    const to = e.relatedTarget;
    if (to && el.contains(to)) return;
    hide();
  });

  document.addEventListener('focusin', (e) => {
    const el = tipTarget(e.target);
    if (!el) return;
    current = el;
    clearTimer();
    show(el);
  });

  document.addEventListener('focusout', hide);
  window.addEventListener('scroll', hide, true);
  window.addEventListener('blur', hide);
})();

// ==================== 支持工单 NUI 模块 ====================
(() => {
  const overlay = document.getElementById('ticket-overlay');
  if (!overlay) return;

  const viewList = document.getElementById('tk-view-list');
  const viewDetail = document.getElementById('tk-view-detail');
  const viewNew = document.getElementById('tk-view-new');
  const tabList = document.getElementById('tk-tab-list');
  const tabNew = document.getElementById('tk-tab-new');
  const closeBtn = document.getElementById('tk-close-btn');
  const refreshBtn = document.getElementById('tk-refresh-btn');
  const listEl = document.getElementById('tk-list-items');

  const detailBack = document.getElementById('tk-detail-back');
  const detailNo = document.getElementById('tk-detail-no');
  const detailStatus = document.getElementById('tk-detail-status');
  const detailProgress = document.getElementById('tk-progress');
  const detailTitle = document.getElementById('tk-detail-title');
  const detailCat = document.getElementById('tk-detail-cat');
  const detailAssignee = document.getElementById('tk-detail-assignee');
  const detailResWrap = document.getElementById('tk-detail-resolution-wrap');
  const detailRes = document.getElementById('tk-detail-resolution');
  const detailTimeline = document.getElementById('tk-detail-timeline');
  const detailMessages = document.getElementById('tk-detail-messages');
  const replyBox = document.getElementById('tk-reply-box');
  const replyInput = document.getElementById('tk-reply-input');
  const replyCaptureBtn = document.getElementById('tk-reply-capture');
  const replyFile = document.getElementById('tk-reply-file');
  const replyShotsEl = document.getElementById('tk-reply-shots');
  const replyTip = document.getElementById('tk-reply-tip');
  const replySendBtn = document.getElementById('tk-reply-send');

  const newTitle = document.getElementById('tk-new-title');
  const newCat = document.getElementById('tk-new-category');
  const newContent = document.getElementById('tk-new-content');
  const newFile = document.getElementById('tk-new-file');
  const newShotsEl = document.getElementById('tk-new-shots');
  const captureHint = document.getElementById('tk-capture-hint');
  const recaptureBtn = document.getElementById('tk-recapture-btn');
  const submitBtn = document.getElementById('tk-submit-btn');

  let currentTab = 'list';
  let currentTicketId = 0;
  let newShots = [];
  let replyShots = [];
  let ticketPage = 1;
  let ticketTotal = 0;
  let ticketPageSize = 20;

  const STATUS_TEXT = {
    open: '待受理',
    in_progress: '处理中',
    waiting_player: '等待补充',
    resolved: '已解决',
    closed: '已关闭'
  };
  const CAT_TEXT = {
    bug: 'Bug 反馈',
    player_report: '玩家举报',
    appeal: '封禁/处罚申诉',
    stuck: '卡住/异常求助',
    refund: '物品/资产异常',
    other: '其它咨询'
  };

  function switchView(mode) {
    currentTab = mode;
    viewList.classList.toggle('hidden', mode !== 'list');
    viewDetail.classList.toggle('hidden', mode !== 'detail');
    viewNew.classList.toggle('hidden', mode !== 'new');
    tabList.classList.toggle('active', mode === 'list' || mode === 'detail');
    tabNew.classList.toggle('active', mode === 'new');
    if (mode === 'new' && newShots.length === 0) {
      captureGameScreen();
    }
  }

  function isSafeTicketImageSrc(src) {
    if (typeof src !== 'string') return false;
    const s = src.trim();
    return s.startsWith('data:image/') || s.startsWith('/api/v1/tickets/assets/');
  }

  function renderShotThumbnails(container, arr, onRemove) {
    container.innerHTML = '';
    arr.forEach((src, idx) => {
      if (!isSafeTicketImageSrc(src)) return;
      const card = document.createElement('div');
      card.className = 'tk-shot-card';
      const img = document.createElement('img');
      img.src = src;
      img.onclick = () => {
        const box = document.createElement('div');
        box.className = 'tk-lightbox';
        const big = document.createElement('img');
        big.src = src;
        box.appendChild(big);
        box.onclick = () => box.remove();
        document.body.appendChild(box);
      };
      card.appendChild(img);
      if (onRemove) {
        const del = document.createElement('button');
        del.type = 'button';
        del.className = 'tk-shot-del';
        del.textContent = '✕';
        del.onclick = () => onRemove(idx);
        card.appendChild(del);
      }
      container.appendChild(card);
    });
  }

  async function fileToCompressedDataURL(fileOrBlob) {
    return new Promise((resolve) => {
      const reader = new FileReader();
      reader.onload = () => {
        const img = new Image();
        img.onload = () => {
          const maxW = 1280;
          const scale = img.width > maxW ? maxW / img.width : 1;
          const canvas = document.createElement('canvas');
          canvas.width = Math.round(img.width * scale);
          canvas.height = Math.round(img.height * scale);
          const ctx = canvas.getContext('2d');
          ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
          resolve(canvas.toDataURL('image/jpeg', 0.82));
        };
        img.onerror = () => resolve(null);
        img.src = String(reader.result || '');
      };
      reader.onerror = () => resolve(null);
      reader.readAsDataURL(fileOrBlob);
    });
  }

  async function addFilesToShots(files, targetArr, container, onRemove) {
    for (const f of Array.from(files || [])) {
      if (targetArr.length >= 4) break;
      if (!f.type.startsWith('image/')) continue;
      const dataUrl = await fileToCompressedDataURL(f);
      if (dataUrl) targetArr.push(dataUrl);
    }
    renderShotThumbnails(container, targetArr, onRemove);
  }

  async function captureCfxGameViewDataURL() {
    const w = Math.max(1, window.innerWidth || 1280);
    const h = Math.max(1, window.innerHeight || 720);
    const glCanvas = document.createElement('canvas');
    glCanvas.width = w;
    glCanvas.height = h;
    const gl = glCanvas.getContext('webgl', { preserveDrawingBuffer: true, antialias: false });
    if (!gl) return null;

    const vsSrc = `
      attribute vec2 aPos;
      varying vec2 vUv;
      void main() {
        vUv = vec2(aPos.x * 0.5 + 0.5, 0.5 - aPos.y * 0.5);
        gl_Position = vec4(aPos, 0.0, 1.0);
      }
    `;
    const fsSrc = `
      precision mediump float;
      varying vec2 vUv;
      uniform sampler2D tDiffuse;
      void main() {
        gl_FragColor = texture2D(tDiffuse, vUv);
      }
    `;
    const compile = (type, src) => {
      const s = gl.createShader(type);
      gl.shaderSource(s, src);
      gl.compileShader(s);
      return s;
    };
    const prog = gl.createProgram();
    gl.attachShader(prog, compile(gl.VERTEX_SHADER, vsSrc));
    gl.attachShader(prog, compile(gl.FRAGMENT_SHADER, fsSrc));
    gl.linkProgram(prog);
    gl.useProgram(prog);

    const buf = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buf);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
    const loc = gl.getAttribLocation(prog, 'aPos');
    gl.enableVertexAttribArray(loc);
    gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);

    const tex = gl.createTexture();
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 255]));
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    // FiveM x-cfx-game-view 魔法参数序列（与 screenshot-basic CfxTexture 一致）
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.MIRRORED_REPEAT);
    gl.texParameterf(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
    gl.uniform1i(gl.getUniformLocation(prog, 'tDiffuse'), 0);

    gl.viewport(0, 0, w, h);
    await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)));
    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);

    const pixels = new Uint8Array(w * h * 4);
    gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, pixels);

    // 校验是否确实抓到了非全黑游戏画面
    let hasColor = false;
    for (let i = 0; i < pixels.length; i += 64) {
      if (pixels[i] > 2 || pixels[i + 1] > 2 || pixels[i + 2] > 2) {
        hasColor = true;
        break;
      }
    }
    if (!hasColor) return null;

    const outCanvas = document.createElement('canvas');
    const maxW = 1280;
    const scale = w > maxW ? maxW / w : 1;
    outCanvas.width = Math.max(1, Math.round(w * scale));
    outCanvas.height = Math.max(1, Math.round(h * scale));

    const tmpCanvas = document.createElement('canvas');
    tmpCanvas.width = w;
    tmpCanvas.height = h;
    const tmpCtx = tmpCanvas.getContext('2d');
    const imgData = new ImageData(new Uint8ClampedArray(pixels.buffer), w, h);
    tmpCtx.putImageData(imgData, 0, 0);

    const outCtx = outCanvas.getContext('2d');
    outCtx.drawImage(tmpCanvas, 0, 0, outCanvas.width, outCanvas.height);
    return outCanvas.toDataURL('image/jpeg', 0.85);
  }

  async function captureGameScreen(targetArr = newShots, targetEl = newShotsEl, hintEl = captureHint) {
    if (hintEl) hintEl.textContent = '正在通过 x-cfx-game-view 截取当前游戏画面...';
    const wasHidden = overlay.classList.contains('hidden');
    overlay.style.opacity = '0';
    try {
      await new Promise((r) => setTimeout(r, 60));
      const dataUrl = await captureCfxGameViewDataURL();
      if (!wasHidden) overlay.style.opacity = '';
      if (dataUrl && targetArr.length < 4) {
        targetArr.unshift(dataUrl);
        const removeFn = (i) => {
          targetArr.splice(i, 1);
          renderShotThumbnails(targetEl, targetArr, removeFn);
        };
        renderShotThumbnails(targetEl, targetArr, removeFn);
        if (hintEl) hintEl.textContent = '已截取当前游戏画面（也可继续 Ctrl+V 粘贴或上传更多截图）。';
        return;
      }
      if (targetArr.length >= 4 && hintEl) {
        hintEl.textContent = '最多支持附加 4 张截图，请先移除部分截图后再试。';
        return;
      }
    } catch {
      // 忽略异常并进入兜底提示
    } finally {
      if (!wasHidden) overlay.style.opacity = '';
    }
    if (hintEl) hintEl.textContent = '提示：当前环境未能自动抓帧，可按 Win+Shift+S / PrintScreen 后直接在此 Ctrl+V 粘贴截图，或点击「选择图片」。';
  }

  function renderList(items, append = false, page = 1, total = 0, pageSize = 20) {
    if (!append) {
      listEl.innerHTML = '';
      ticketPage = 1;
    }
    const previousMore = document.getElementById('tk-list-more');
    if (previousMore) previousMore.remove();
    if (!items || !items.length) {
      if (!append) {
        listEl.innerHTML = '<div class="tk-hint" style="padding:24px;text-align:center;">您暂未提交过任何支持工单，点击右上角「提交新工单」即可发起求助。</div>';
      }
      return;
    }
    for (const t of items) {
      const card = document.createElement('div');
      card.className = 'tk-item';
      card.innerHTML = `
        <div class="tk-item-top">
          <span class="tk-item-title">${escapeHtml(t.title)}</span>
          <span class="tk-status-badge ${escapeHtml(t.status)}">${STATUS_TEXT[t.status] || escapeHtml(t.status)}</span>
        </div>
        <div class="tk-item-meta">
          <span>编号：${escapeHtml(t.ticket_no)}</span>
          <span>类型：${CAT_TEXT[t.category] || escapeHtml(t.category)}</span>
          <span>负责人：${escapeHtml(t.assignee_name || '待受理')}</span>
        </div>
      `;
      card.onclick = () => {
        currentTicketId = t.id;
        postNUI('ticketGetDetail', { ticket_id: t.id });
      };
      listEl.appendChild(card);
    }
    ticketPage = Number(page) || 1;
    ticketTotal = Number(total) || 0;
    ticketPageSize = Number(pageSize) || 20;
    if (ticketPage * ticketPageSize < ticketTotal) {
      const moreBtn = document.createElement('button');
      moreBtn.id = 'tk-list-more';
      moreBtn.type = 'button';
      moreBtn.textContent = '加载更多工单';
      moreBtn.className = 'tk-btn-ghost tk-list-more';
      moreBtn.onclick = () => {
        moreBtn.disabled = true;
        moreBtn.textContent = '加载中...';
        postNUI('ticketRefreshList', { page: ticketPage + 1 });
      };
      listEl.appendChild(moreBtn);
    }
  }

  function renderDetail(data) {
    const t = data && data.ticket;
    if (!t) return;
    currentTicketId = t.id;
    detailNo.textContent = t.ticket_no;
    detailStatus.className = 'tk-status-badge ' + t.status;
    detailStatus.textContent = STATUS_TEXT[t.status] || t.status;
    detailTitle.textContent = t.title;
    detailCat.textContent = CAT_TEXT[t.category] || t.category;
    detailAssignee.textContent = t.assignee_name || '待受理';

    const steps = [
      { key: 'open', label: '1. 已提交（待受理）' },
      { key: 'in_progress', label: '2. 管理员处理中' },
      { key: 'waiting_player', label: '3. 沟通补充' },
      { key: 'resolved', label: t.status === 'closed' ? '4. 已关闭' : '4. 已解决' }
    ];
    const order = { open: 0, in_progress: 1, waiting_player: 2, resolved: 3, closed: 3 };
    const curIdx = order[t.status] ?? 0;
    detailProgress.innerHTML = steps
      .map((s, idx) => {
        const cls = idx < curIdx ? 'done' : idx === curIdx ? 'current' : '';
        return `<div class="tk-step ${cls}">${s.label}</div>`;
      })
      .join('');

    if (t.resolution) {
      detailResWrap.classList.remove('hidden');
      detailRes.textContent = t.resolution;
    } else {
      detailResWrap.classList.add('hidden');
    }

    const tls = data.timelines || [];
    detailTimeline.innerHTML = tls
      .map((tl) => `<div class="tk-tl-row"><span>${escapeHtml(tl.detail)}</span><span class="tk-tl-time">${new Date(tl.created_at).toLocaleString('zh-CN', { hour12: false })}</span></div>`)
      .join('') || '<div class="tk-hint" style="padding:4px 0;">暂无流程记录</div>';

    // 将工单初始问题描述与截图作为第一条沟通附言展示
    const allMsgs = [
      {
        sender_type: 'player',
        sender_name: t.player_name || '我',
        content: t.content || '',
        attachments: t.screenshots || [],
        created_at: t.created_at
      },
      ...(data.messages || [])
    ];
    detailMessages.innerHTML = '';
    for (const m of allMsgs) {
      const isAdmin = m.sender_type === 'admin';
      const row = document.createElement('div');
      row.className = 'tk-msg-row ' + (isAdmin ? 'admin' : 'player');
      const timeStr = new Date(m.created_at).toLocaleString('zh-CN', { hour12: false });
      row.innerHTML = `
        <div class="tk-msg-meta">
          <span class="tk-msg-role">${isAdmin ? '管理员' : '我'}</span>
          <span>${escapeHtml(m.sender_name)}</span>
          <span>·</span>
          <span>${timeStr}</span>
        </div>
        <div class="tk-msg-bubble">${escapeHtml(m.content || (m.attachments?.length ? '[图片]' : ''))}</div>
      `;
      if (m.attachments && m.attachments.length) {
        const shotsDiv = document.createElement('div');
        shotsDiv.className = 'tk-shots';
        renderShotThumbnails(shotsDiv, m.attachments, null);
        row.querySelector('.tk-msg-bubble').appendChild(shotsDiv);
      }
      detailMessages.appendChild(row);
    }
    detailMessages.scrollTop = detailMessages.scrollHeight;

    replyBox.classList.toggle('hidden', t.status === 'closed');
    switchView('detail');
  }

  tabList.onclick = () => {
    switchView('list');
    postNUI('ticketRefreshList');
  };
  tabNew.onclick = () => switchView('new');
  detailBack.onclick = () => {
    switchView('list');
    postNUI('ticketRefreshList');
  };
  refreshBtn.onclick = () => postNUI('ticketRefreshList');
  closeBtn.onclick = () => {
    overlay.classList.add('hidden');
    postNUI('ticketClose');
  };
  recaptureBtn.onclick = () => captureGameScreen(newShots, newShotsEl, captureHint);
  if (replyCaptureBtn) {
    replyCaptureBtn.onclick = () => captureGameScreen(replyShots, replyShotsEl, replyTip);
  }

  newFile.onchange = (e) => {
    const removeFn = (i) => {
      newShots.splice(i, 1);
      renderShotThumbnails(newShotsEl, newShots, removeFn);
    };
    addFilesToShots(e.target.files, newShots, newShotsEl, removeFn);
    e.target.value = '';
  };

  replyFile.onchange = (e) => {
    const removeFn = (i) => {
      replyShots.splice(i, 1);
      renderShotThumbnails(replyShotsEl, replyShots, removeFn);
    };
    addFilesToShots(e.target.files, replyShots, replyShotsEl, removeFn);
    e.target.value = '';
  };

  overlay.addEventListener('paste', (e) => {
    const items = e.clipboardData && e.clipboardData.items;
    if (!items) return;
    const files = [];
    for (const it of items) {
      if (it.kind === 'file' && it.type.startsWith('image/')) {
        const f = it.getAsFile();
        if (f) files.push(f);
      }
    }
    if (!files.length) return;
    e.preventDefault();
    if (currentTab === 'new') {
      const removeFn = (i) => {
        newShots.splice(i, 1);
        renderShotThumbnails(newShotsEl, newShots, removeFn);
      };
      addFilesToShots(files, newShots, newShotsEl, removeFn);
    } else if (currentTab === 'detail') {
      const removeFn = (i) => {
        replyShots.splice(i, 1);
        renderShotThumbnails(replyShotsEl, replyShots, removeFn);
      };
      addFilesToShots(files, replyShots, replyShotsEl, removeFn);
    }
  });

  submitBtn.onclick = () => {
    const title = (newTitle.value || '').trim();
    const content = (newContent.value || '').trim();
    if (!title || !content) return;
    submitBtn.disabled = true;
    postNUI('ticketCreate', {
      title,
      category: newCat.value || 'other',
      content,
      screenshots: newShots
    });
  };

  replySendBtn.onclick = () => {
    const content = (replyInput.value || '').trim();
    if (!currentTicketId || (!content && !replyShots.length)) return;
    replySendBtn.disabled = true;
    postNUI('ticketReply', {
      ticket_id: currentTicketId,
      content,
      attachments: replyShots
    });
  };

  window.addEventListener('keydown', (e) => {
    if (overlay.classList.contains('hidden')) return;
    if (e.key === 'Escape') {
      e.preventDefault();
      overlay.classList.add('hidden');
      postNUI('ticketClose');
    }
  });

  window.addEventListener('message', (ev) => {
    const d = ev.data || {};
    if (d.type === 'ticketOpen') {
      overlay.classList.remove('hidden');
      switchView('list');
    } else if (d.type === 'ticketForceClose') {
      overlay.classList.add('hidden');
      switchView('list');
    } else if (d.type === 'ticketList') {
      if (d.ok) renderList(d.items || [], Number(d.page || 1) > 1, d.page, d.total, d.page_size);
      else renderList([], false, 1, 0, 20);
    } else if (d.type === 'ticketDetail') {
      if (d.ok && d.data) renderDetail(d.data);
    } else if (d.type === 'ticketCreateResult') {
      submitBtn.disabled = false;
      if (d.ok) {
        newTitle.value = '';
        newContent.value = '';
        newShots = [];
        renderShotThumbnails(newShotsEl, newShots, null);
        switchView('list');
        postNUI('ticketRefreshList');
      }
    } else if (d.type === 'ticketReplyResult') {
      replySendBtn.disabled = false;
      if (d.ok) {
        replyInput.value = '';
        replyShots = [];
        renderShotThumbnails(replyShotsEl, replyShots, null);
        if (currentTicketId) postNUI('ticketGetDetail', { ticket_id: currentTicketId });
      }
    }
  });
})();
