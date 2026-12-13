// Deeplog 设计稿 v0.2 — Home + 全屏计时页（glacier / sage 双配色）
// v0.2 变更（依据 Apple HIG Color / Motion 自查）：
//   1. 次级文字对比度提升至 ≥0.6（HIG：避免文字与背景融合）
//   2. Sage 主按钮文字改深色（白字对比度 2.5:1 不达标 → 深字 5.4:1）
//   3. 进度弧起点转到 12 点钟方向（iOS 惯例）
//   4. 补 Home indicator；画布右侧加 Motion Spec 注解块
// 运行：openpencil eval --stdin < docs/design/draft-01-home-timer.js

const W = 393, H = 852; // iPhone 15 Pro 逻辑分辨率

const palettes = {
  glacier: {
    bg:   { r: 0.078, g: 0.078, b: 0.078 }, // 深炭黑
    accent: { r: 0.62, g: 0.83, b: 0.95 },  // 冰蓝
    fg:   { r: 1, g: 1, b: 1 },
    buttonText: { r: 0.078, g: 0.078, b: 0.078 }, // 深字在浅冰蓝上（对比 ≈10:1）
    name: "Glacier",
  },
  sage: {
    bg:   { r: 0.96, g: 0.95, b: 0.92 },   // 暖米白
    accent: { r: 0.55, g: 0.68, b: 0.55 }, // 鼠尾草绿
    fg:   { r: 0.15, g: 0.15, b: 0.15 },
    buttonText: { r: 0.15, g: 0.15, b: 0.15 }, // 深字（白字仅 2.5:1，HIG 不达标）
    name: "Sage",
  },
};

// 字体一次性加载
for (const style of ["Regular", "Medium", "SemiBold"]) {
  await figma.loadFontAsync({ family: "Inter", style });
}
const F = (style) => ({ family: "Inter", style });

// 清理：清空当前页，保证脚本可重复运行
for (const n of [...figma.currentPage.children]) n.remove();

figma.currentPage.name = "Home + Timer";

function solid(c, opacity = 1) {
  return { type: "SOLID", color: c, opacity };
}

function text(parent, str, size, style, color, x, y, opts = {}) {
  const t = figma.createText();
  t.fontName = F(style);
  t.characters = str;
  t.fontSize = size;
  t.fills = [solid(color, opts.opacity ?? 1)];
  if (opts.letterSpacing) t.letterSpacing = { value: opts.letterSpacing, unit: "PIXELS" };
  if (opts.align) t.textAlignHorizontal = opts.align;
  t.textAutoResize = "WIDTH_AND_HEIGHT";
  if (opts.name) t.name = opts.name;
  parent.appendChild(t);
  if (opts.centerIn !== undefined) {
    t.x = opts.centerIn - t.width / 2;
    t.y = y;
  } else {
    t.x = x; t.y = y;
  }
  return t;
}

function pill(parent, x, y, w, h, fill, radius, name) {
  const r = figma.createRectangle();
  r.resize(w, h);
  r.cornerRadius = radius;
  r.fills = fill ? [fill] : [];
  if (name) r.name = name;
  parent.appendChild(r);
  r.x = x; r.y = y;
  return r;
}

// 环内文字组：按各行实际高度自动垂直居中于 (cx, cy)，水平居中于 cx
function stackCentered(parent, specs, cx, cy, gap = 4, dy = 0) {
  const made = specs.map(s => {
    const t = figma.createText();
    t.fontName = F(s.style);
    t.characters = s.str;
    t.fontSize = s.size;
    t.fills = [solid(s.color, s.opacity ?? 1)];
    if (s.letterSpacing) t.letterSpacing = { value: s.letterSpacing, unit: "PIXELS" };
    t.textAutoResize = "WIDTH_AND_HEIGHT";
    if (s.name) t.name = s.name;
    parent.appendChild(t);
    return t;
  });
  const total = made.reduce((acc, t) => acc + t.height, 0) + gap * (made.length - 1);
  let y = cy - total / 2 + dy;
  for (const t of made) {
    t.x = cx - t.width / 2;
    t.y = y;
    y += t.height + gap;
  }
  return made;
}

function ring(parent, cx, cy, size, accent, fg, ratio, trackOpacity, weight = 12) {
  // 轨道：细描边圆
  const track = figma.createEllipse();
  track.name = "ring-track";
  track.resize(size, size);
  track.fills = [];
  track.strokes = [solid(accent, trackOpacity)];
  track.strokeWeight = weight;
  parent.appendChild(track);
  track.x = cx - size / 2; track.y = cy - size / 2;
  // 进度弧：dashPattern 模拟，旋转到 12 点钟起点（iOS 惯例）
  if (ratio > 0) {
    const arc = figma.createEllipse();
    arc.name = "ring-progress";
    arc.resize(size, size);
    arc.fills = [];
    arc.strokes = [solid(accent)];
    arc.strokeWeight = weight;
    arc.strokeCap = "ROUND";
    const C = Math.PI * size;
    arc.dashPattern = [Math.max(1, C * ratio - weight), C * (1 - ratio) + weight + 1];
    parent.appendChild(arc);
    // 椭圆 dash 从 3 点钟开始；整体旋转 90° CCW 后 3 点钟 → 12 点钟
    // relativeTransform: 旋转 θ=90°（cos=0, sin=1），并平移使圆心落在 (cx, cy)
    arc.relativeTransform = [
      [0, -1, cx + size / 2],
      [1, 0, cy - size / 2],
    ];
  }
  return { track };
}

// 齿轮占位（圆环 + 中点）
function gear(parent, cx, cy, color, opacity = 1) {
  const g = figma.createEllipse();
  g.resize(22, 22);
  g.fills = [];
  g.strokes = [solid(color, opacity)];
  g.strokeWeight = 2;
  parent.appendChild(g);
  g.x = cx - 11; g.y = cy - 11;
  const dot = figma.createEllipse();
  dot.resize(6, 6);
  dot.fills = [solid(color, opacity)];
  parent.appendChild(dot);
  dot.x = cx - 3; dot.y = cy - 3;
}

function tabBar(parent, palette, activeIndex) {
  const items = ["Home", "Projects", "Insights"];
  const y = H - 84;
  items.forEach((label, i) => {
    const cx = W / 6 + i * (W / 3);
    const active = i === activeIndex;
    // 图标占位（实现用 SF Symbols：house / folder / chart.bar）
    const dot = figma.createEllipse();
    dot.resize(10, 10);
    dot.fills = [solid(palette.accent, active ? 1 : 0.35)];
    parent.appendChild(dot);
    dot.x = cx - 5; dot.y = y;
    text(parent, label, 10, active ? "Medium" : "Regular", palette.fg,
      0, y + 16, { centerIn: cx, opacity: active ? 0.95 : 0.55 });
  });
  // Home indicator
  const hi = figma.createRectangle();
  hi.name = "home-indicator";
  hi.resize(134, 5);
  hi.cornerRadius = 2.5;
  hi.fills = [solid(palette.fg, 0.3)];
  parent.appendChild(hi);
  hi.x = (W - 134) / 2; hi.y = H - 9;
}

function drawHome(p, x0) {
  const f = figma.createFrame();
  f.name = `DL-Home-${p.name}`;
  f.resize(W, H);
  f.cornerRadius = 40;
  f.fills = [solid(p.bg)];
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = 120;

  const sec = p.fg;

  // 顶栏：项目名 + 用户自定义目标（goal 为空时隐藏副标题）
  text(f, "Piano", 17, "SemiBold", sec, 24, 64, { opacity: 0.95, name: "project-title" });
  text(f, "Play Chopin's Nocturnes", 12, "Regular", sec, 24, 88, { opacity: 0.6, name: "project-goal" });
  gear(f, W - 40, 76, sec, 0.8);

  // 进度环：目标 100h，累计 72h（展示中间态 72%）；文字组精确居中于环心
  ring(f, W / 2, 320, 240, p.accent, sec, 0.72, 0.22);
  stackCentered(f, [
    { str: "72.0", size: 46, style: "SemiBold", color: sec, name: "ring-value" },
    { str: "of 100 h", size: 14, style: "Regular", color: sec, opacity: 0.6 },
  ], W / 2, 320, 4);

  // 今日 / 本周：两等分栏，栏内居中（Apple 统计行惯例）
  const colL = W * 0.25, colR = W * 0.75;
  text(f, "1.2 h", 22, "SemiBold", sec, 0, 480, { centerIn: colL, name: "stat-today" });
  text(f, "Today", 13, "Regular", sec, 0, 512, { centerIn: colL, opacity: 0.6 });
  text(f, "6.4 h", 22, "SemiBold", sec, 0, 480, { centerIn: colR, name: "stat-week" });
  text(f, "This week", 13, "Regular", sec, 0, 512, { centerIn: colR, opacity: 0.6 });

  // 开始按钮（全屏唯一强调色底控件 —— HIG: 强调留给主操作）
  pill(f, (W - 200) / 2, 576, 200, 56, solid(p.accent), 28, "btn-start");
  text(f, "Start", 18, "SemiBold", p.buttonText, 0, 594, { centerIn: W / 2 });

  // 最近一次记录（Ive 本质减法：卡片降级为一行 caption）
  text(f, "Last: Yesterday · 45 min", 12, "Regular", sec, 0, 656,
    { centerIn: W / 2, opacity: 0.6, name: "last-session" });

  tabBar(f, p, 0);
  return f;
}

function drawTimer(p, x0) {
  const f = figma.createFrame();
  f.name = `DL-Timer-${p.name}`;
  f.resize(W, H);
  f.cornerRadius = 40;
  f.fills = [solid(p.bg)];
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = 120;

  const sec = p.fg;

  // 顶部：项目名 + 返回
  text(f, "‹", 22, "Regular", sec, 28, 60, { opacity: 0.6 });
  text(f, "Piano", 17, "SemiBold", sec, 0, 64, { centerIn: W / 2 });

  // 沉浸计时环（当前段示意 30%）；文字组居中于环心
  ring(f, W / 2, 330, 280, p.accent, sec, 0.3, 0.16);
  stackCentered(f, [
    { str: "01:23:45", size: 48, style: "SemiBold", color: sec, letterSpacing: 2, name: "elapsed" },
    { str: "running · since 09:12", size: 13, style: "Regular", color: sec, opacity: 0.6 },
  ], W / 2, 330, 6);

  // 今日小计（避开环底边）
  text(f, "Today 1.2 h · Total 72.0 h", 13, "Regular", sec, 0, 500, { centerIn: W / 2, opacity: 0.6 });

  // 暂停（次级：中性底 + 强调色文字）/ 结束（主操作：强调色底）
  pill(f, 36, 560, 148, 52, solid(p.fg, 0.08), 26, "btn-pause");
  text(f, "Pause", 16, "Medium", p.accent, 0, 576, { centerIn: 110 });
  pill(f, 209, 560, 148, 52, solid(p.accent), 26, "btn-end");
  text(f, "End session", 16, "SemiBold", p.buttonText, 0, 576, { centerIn: 283 });

  // 会话焦点（Ericsson：有目的的时段；开始后一行可填，可跳过；反思移至结束 sheet）
  pill(f, 36, 644, W - 72, 56, solid(p.fg, 0.05), 14, "field-focus");
  text(f, "Focus · Nocturne No.2, bars 1–24", 13, "Regular", sec, 52, 662, { opacity: 0.85 });

  // Deep Mode 入口：时长选择 sheet（25 / 45 / 60 / 自定义）→ 承诺式全屏
  text(f, "Deep Mode ›", 15, "Medium", p.accent, 0, 736, { centerIn: W / 2, name: "deepmode-entry" });

  // 沉浸页无 Tab Bar —— 底部留白即设计意图
  text(f, "(immersive · no tab bar)", 10, "Regular", sec, 0, H - 40, { centerIn: W / 2, opacity: 0.25 });
  return f;
}

// Deep Mode（源自一加禅定模式 · iOS 诚实实现）：
// 选定时长一次承诺到底，无暂停；离开 App 即标记会话中断（不惩罚）；
// 真锁机引导用户开系统 Guided Access（设置页）。环呼吸 = 会话存活的可视化。
function drawDeepMode(p, x0, y0) {
  const f = figma.createFrame();
  f.name = `DL-DeepMode-${p.name}`;
  f.resize(W, H);
  f.cornerRadius = 40;
  f.fills = [solid(p.bg)];
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = y0;

  const sec = p.fg;

  // 顶部小标签
  text(f, "DEEP MODE", 11, "Medium", p.accent, 0, 72, { centerIn: W / 2, letterSpacing: 3, name: "deepmode-label" });

  // 承诺时长环：45 分钟会话，已过 65% → 剩余 15:45；文字组居中于环心
  ring(f, W / 2, 330, 280, p.accent, sec, 0.65, 0.16);
  stackCentered(f, [
    { str: "15:45", size: 56, style: "SemiBold", color: sec, letterSpacing: 2, name: "remaining" },
    { str: "Piano", size: 15, style: "Medium", color: sec, opacity: 0.9 },
  ], W / 2, 330, 8);

  // 会话焦点 + 说明（focus 于进入 Deep Mode 时输入；Ive：留白即内容，不加别的）
  text(f, "Focus · Nocturne bars 1–24", 13, "Medium", sec, 0, 500, { centerIn: W / 2, opacity: 0.85 });
  text(f, "45 min session · started 09:12", 13, "Regular", sec, 0, 524, { centerIn: W / 2, opacity: 0.6 });

  // 唯一出口：提前结束（需确认；不惩罚、如实记录）
  text(f, "End early", 16, "Medium", p.accent, 0, 736, { centerIn: W / 2, name: "end-early" });
  text(f, "Leaving the app marks this session interrupted", 11, "Regular", sec, 0, 780, { centerIn: W / 2, opacity: 0.4 });

  // Home indicator
  const hi = figma.createRectangle();
  hi.name = "home-indicator";
  hi.resize(134, 5);
  hi.cornerRadius = 2.5;
  hi.fills = [solid(sec, 0.3)];
  f.appendChild(hi);
  hi.x = (W - 134) / 2; hi.y = H - 9;
  return f;
}

// 第二行：Deep Mode
text(figma.currentPage, "Deep Mode — 承诺式沉浸（无暂停 · 中断如实记录 · 真锁机走 Guided Access）",
  14, "SemiBold", { r: 0.3, g: 0.3, b: 0.3 }, 0, 1000);
drawDeepMode(palettes.glacier, 0, 1040);
drawDeepMode(palettes.sage, W + 80, 1040);

// 新建项目表单卡（sheet 预览；Projects 批次出完整版）。goal 在此录入。
function drawNewProjectSheet(p, x0, y0) {
  const cw = 340, ch = 500;
  const f = figma.createFrame();
  f.name = `DL-NewProject-${p.name}`;
  f.resize(cw, ch);
  f.cornerRadius = 24;
  f.fills = [solid(p.bg)];
  f.strokes = [solid(p.fg, 0.15)];
  f.strokeWeight = 1;
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = y0;

  const sec = p.fg;

  // grabber
  pill(f, (cw - 36) / 2, 10, 36, 5, solid(sec, 0.25), 2.5, "grabber");
  text(f, "New Project", 17, "SemiBold", sec, 24, 30);

  // NAME
  text(f, "NAME", 10, "Medium", sec, 24, 74, { letterSpacing: 1.5, opacity: 0.5 });
  pill(f, 24, 94, cw - 48, 44, solid(sec, 0.06), 12, "field-name");
  text(f, "Piano", 15, "Regular", sec, 40, 107);

  // GOAL（用户自定义目标 —— Home 副标题来源）
  text(f, "GOAL (OPTIONAL)", 10, "Medium", sec, 24, 154, { letterSpacing: 1.5, opacity: 0.5 });
  pill(f, 24, 174, cw - 48, 44, solid(sec, 0.06), 12, "field-goal");
  text(f, "I want to play Chopin's Nocturnes", 13, "Regular", sec, 40, 187);
  text(f, "Your why — shown under the title on Home", 11, "Regular", sec, 24, 224, { opacity: 0.4 });

  // TARGET HOURS
  text(f, "TARGET HOURS (OPTIONAL)", 10, "Medium", sec, 24, 252, { letterSpacing: 1.5, opacity: 0.5 });
  pill(f, 24, 272, cw - 48, 44, solid(sec, 0.06), 12, "field-target");
  text(f, "100 h", 15, "Regular", sec, 40, 285);

  // ACCENT
  text(f, "ACCENT", 10, "Medium", sec, 24, 332, { letterSpacing: 1.5, opacity: 0.5 });
  const accents = [
    { r: 0.55, g: 0.68, b: 0.55 }, { r: 0.62, g: 0.83, b: 0.95 },
    { r: 0.80, g: 0.62, b: 0.55 }, { r: 0.65, g: 0.62, b: 0.82 },
    { r: 0.58, g: 0.65, b: 0.72 },
  ];
  accents.forEach((c, i) => {
    const d = figma.createEllipse();
    d.resize(28, 28);
    d.fills = [solid(c)];
    d.strokes = i === 0 ? [solid(sec, 0.8)] : [];
    d.strokeWeight = 2;
    f.appendChild(d);
    d.x = 24 + i * 40; d.y = 352;
  });

  // Create 按钮
  pill(f, 24, ch - 74, cw - 48, 50, solid(p.accent), 25, "btn-create");
  text(f, "Create Project", 16, "SemiBold", p.buttonText, 0, ch - 59, { centerIn: cw / 2 });
}
text(figma.currentPage, "New Project sheet（goal 字段在此录入）", 14, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, (W + 80) * 2, 1000);
drawNewProjectSheet(palettes.glacier, (W + 80) * 2, 1040);
drawNewProjectSheet(palettes.sage, (W + 80) * 3 - 80, 1040);

// 主题画廊：8 款 iPhone 配色主题（与 DeeplogUI Theme 目录一一对应）
const iphoneThemes = [
  { name: "Blue Hour",        bg: { r: 0.055, g: 0.067, b: 0.086 }, accent: { r: 0.62,  g: 0.83,  b: 0.95  }, fg: { r: 0.96,  g: 0.96,  b: 0.96  } },
  { name: "Nocturne",     bg: { r: 0.078, g: 0.063, b: 0.102 }, accent: { r: 0.651, g: 0.576, b: 0.784 }, fg: { r: 0.96,  g: 0.95,  b: 0.97  } },
  { name: "Eclipse",     bg: { r: 0.071, g: 0.071, b: 0.071 }, accent: { r: 0.659, g: 0.698, b: 0.737 }, fg: { r: 0.95,  g: 0.95,  b: 0.95  } },
  { name: "Golden Hour", bg: { r: 0.090, g: 0.071, b: 0.047 }, accent: { r: 0.753, g: 0.647, b: 0.471 }, fg: { r: 0.96,  g: 0.94,  b: 0.91  } },
  { name: "Sage",           bg: { r: 0.96,  g: 0.95,  b: 0.92  }, accent: { r: 0.55,  g: 0.68,  b: 0.55  }, fg: { r: 0.15,  g: 0.15,  b: 0.15  } },
  { name: "Dawn",     bg: { r: 0.941, g: 0.957, b: 0.969 }, accent: { r: 0.498, g: 0.651, b: 0.788 }, fg: { r: 0.10,  g: 0.12,  b: 0.13  } },
  { name: "Lamplight",       bg: { r: 0.965, g: 0.957, b: 0.937 }, accent: { r: 0.659, g: 0.561, b: 0.361 }, fg: { r: 0.11,  g: 0.10,  b: 0.09  } },
  { name: "First Blush",            bg: { r: 0.973, g: 0.945, b: 0.937 }, accent: { r: 0.847, g: 0.604, b: 0.557 }, fg: { r: 0.12,  g: 0.10,  b: 0.10  } },
];

function drawThemeGallery(x0, y0) {
  const gw = 4 * 150 + 3 * 16 + 32;
  const gh = 44 + 2 * 150 + 16;
  const card = figma.createFrame();
  card.name = "DL-ThemeGallery";
  card.resize(gw, gh);
  card.cornerRadius = 24;
  card.fills = [solid({ r: 0.93, g: 0.93, b: 0.9 })];
  card.strokes = [solid({ r: 0.8, g: 0.8, b: 0.78 })];
  card.strokeWeight = 1;
  card.clipsContent = true;
  figma.currentPage.appendChild(card);
  card.x = x0; card.y = y0;

  text(card, "Theme — poetic names · id kept stable", 15, "SemiBold",
    { r: 0.2, g: 0.2, b: 0.2 }, 16, 14);
  iphoneThemes.forEach((t, i) => {
    const col = i % 4, row = Math.floor(i / 4);
    const chip = figma.createFrame();
    chip.name = `chip-${t.name}`;
    chip.resize(150, 150);
    chip.cornerRadius = 20;
    chip.fills = [solid(t.bg)];
    chip.strokes = [solid({ r: 0.75, g: 0.75, b: 0.75 })];
    chip.strokeWeight = 1;
    chip.clipsContent = true;
    card.appendChild(chip);
    chip.x = 16 + col * 166; chip.y = 44 + row * 166;
    ring(chip, 75, 62, 60, t.accent, t.fg, 0.65, 0.25, 8);
    text(chip, t.name, 10, t.name.length > 10 ? "Regular" : "Medium",
      t.fg, 0, 120, { centerIn: 75, opacity: 0.85 });
  });
}
text(figma.currentPage, "Theme Gallery（设置页主题选择器预览，与 Theme 代码目录一致）", 14, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, 1740, 1000);
drawThemeGallery(1740, 1040);

// 第三行：主题选择的两个入口 —— Settings-Appearance 页 + Onboarding 选色步
function miniChip(parent, t, x, y, size, selected) {
  const chip = figma.createFrame();
  chip.name = `chip-${t.name}`;
  chip.resize(size, size + 26);
  chip.cornerRadius = 16;
  chip.fills = [solid(t.bg)];
  chip.strokes = selected ? [solid({ r: 0.3, g: 0.55, b: 0.75 })] : [solid({ r: 0.75, g: 0.75, b: 0.75 })];
  chip.strokeWeight = selected ? 2.5 : 1;
  chip.clipsContent = true;
  parent.appendChild(chip);
  chip.x = x; chip.y = y;
  ring(chip, size / 2, 36, size * 0.5, t.accent, t.fg, 0.65, 0.25, 6);
  text(chip, t.name, t.name.length > 9 ? 8 : 9, "Medium", t.fg, 0, size - 8, { centerIn: size / 2, opacity: 0.85 });
  if (selected) {
    const mark = figma.createEllipse();
    mark.resize(18, 18);
    mark.fills = [solid({ r: 0.3, g: 0.55, b: 0.75 })];
    parent.appendChild(mark);
    mark.x = x + size - 14; mark.y = y - 6;
    text(parent, "✓", 10, "SemiBold", { r: 1, g: 1, b: 1 }, mark.x + 4, mark.y - 1);
  }
}

function drawAppearancePage(x0, y0) {
  // 以 Midnight 主题渲染整页（chips 各自带色）
  const p = palettes.glacier;
  const f = figma.createFrame();
  f.name = "DL-Settings-Appearance";
  f.resize(W, H);
  f.cornerRadius = 40;
  f.fills = [solid(p.bg)];
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = y0;

  const sec = p.fg;
  text(f, "‹", 22, "Regular", sec, 28, 60, { opacity: 0.6 });
  text(f, "Appearance", 17, "SemiBold", sec, 0, 64, { centerIn: W / 2 });

  // 跟随系统开关
  pill(f, 24, 108, W - 48, 56, solid(sec, 0.06), 14, "row-follow-system");
  text(f, "Follow System Appearance", 14, "Medium", sec, 40, 118);
  text(f, "Light & dark switch with your iPhone", 11, "Regular", sec, 40, 140, { opacity: 0.5 });
  // toggle（开）
  const tg = pill(f, W - 84, 122, 44, 28, solid(p.accent), 14, "toggle-on");
  const knob = figma.createEllipse();
  knob.resize(22, 22);
  knob.fills = [solid(p.buttonText)];
  f.appendChild(knob);
  knob.x = W - 84 + 19; knob.y = 125;

  // 浅色组
  text(f, "LIGHT", 11, "Medium", sec, 24, 196, { letterSpacing: 1.5, opacity: 0.5 });
  iphoneThemes.slice(4).forEach((t, i) => miniChip(f, t, 24 + i * 88, 216, 72, i === 0));

  // 深色组（当前 Green 被选 → 示意选中态在浅色组）
  text(f, "DARK", 11, "Medium", sec, 24, 336, { letterSpacing: 1.5, opacity: 0.5 });
  iphoneThemes.slice(0, 4).forEach((t, i) => miniChip(f, t, 24 + i * 88, 356, 72, i === 0));

  // 说明
  text(f, "Changes apply instantly across the app", 12, "Regular", sec, 0, 500, { centerIn: W / 2, opacity: 0.5 });

  // Home indicator
  const hi = figma.createRectangle();
  hi.resize(134, 5); hi.cornerRadius = 2.5;
  hi.fills = [solid(sec, 0.3)];
  f.appendChild(hi);
  hi.x = (W - 134) / 2; hi.y = H - 9;
}

function drawOnboardingThemeStep(x0, y0) {
  const cw = 340, ch = 470;
  const f = figma.createFrame();
  f.name = "DL-Onboarding-Theme";
  f.resize(cw, ch);
  f.cornerRadius = 24;
  f.fills = [solid(palettes.glacier.bg)];
  f.strokes = [solid(palettes.glacier.fg, 0.15)];
  f.strokeWeight = 1;
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = y0;

  const sec = palettes.glacier.fg;
  text(f, "Make it yours", 20, "SemiBold", sec, 24, 36);
  text(f, "Pick a theme that matches your iPhone.", 13, "Regular", sec, 24, 66, { opacity: 0.6 });

  // 8 chips 2 行（小号 64）
  iphoneThemes.slice(0, 4).forEach((t, i) => miniChip(f, t, 24 + i * 76, 100, 64, i === 0));
  iphoneThemes.slice(4).forEach((t, i) => miniChip(f, t, 24 + i * 76, 200, 64, false));

  // 按钮
  pill(f, 24, ch - 128, cw - 48, 48, solid(palettes.glacier.accent), 24, "btn-continue");
  text(f, "Continue", 15, "SemiBold", palettes.glacier.buttonText, 0, ch - 116, { centerIn: cw / 2 });
  text(f, "Skip for now", 13, "Regular", palettes.glacier.accent, 0, ch - 64, { centerIn: cw / 2 });
}

text(figma.currentPage, "主题选择入口 —— Appearance 设置页（主入口）", 14, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, 0, 2000);
drawAppearancePage(0, 2040);
text(figma.currentPage, "Onboarding「Make it yours」选色步（可跳过）", 14, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, 473, 2000);
drawOnboardingThemeStep(473, 2040);

// 计时结束确认 sheet（防误触 + 反思备注自然融入结束动作）
function drawEndSheet(p, x0, y0) {
  const cw = 340, ch = 430;
  const f = figma.createFrame();
  f.name = `DL-EndSheet-${p.name}`;
  f.resize(cw, ch);
  f.cornerRadius = 24;
  f.fills = [solid(p.bg)];
  f.strokes = [solid(p.fg, 0.15)];
  f.strokeWeight = 1;
  f.clipsContent = true;
  figma.currentPage.appendChild(f);
  f.x = x0; f.y = y0;
  const sec = p.fg;

  pill(f, (cw - 36) / 2, 10, 36, 5, solid(sec, 0.25), 2.5, "grabber");
  text(f, "Great session", 17, "SemiBold", sec, 24, 32);
  text(f, "45:12 · Piano", 34, "SemiBold", sec, 0, 74, { centerIn: cw / 2, name: "session-summary" });
  text(f, "Started 09:12 · ended 09:58", 12, "Regular", sec, 0, 122, { centerIn: cw / 2, opacity: 0.5 });

  text(f, "REFLECTION (OPTIONAL)", 10, "Medium", sec, 24, 156, { letterSpacing: 1.5, opacity: 0.5 });
  pill(f, 24, 176, cw - 48, 64, solid(sec, 0.06), 12, "field-reflection");
  text(f, "Where did you improve today?", 13, "Regular", sec, 40, 190, { opacity: 0.4 });

  pill(f, 24, ch - 148, cw - 48, 50, solid(p.accent), 25, "btn-save");
  text(f, "Save session", 15, "SemiBold", p.buttonText, 0, ch - 135, { centerIn: cw / 2 });
  text(f, "Discard", 14, "Medium", p.accent, 0, ch - 76, { centerIn: cw / 2 });
  text(f, "Discard removes this session entirely", 10, "Regular", sec, 0, ch - 50, { centerIn: cw / 2, opacity: 0.35 });
}
text(figma.currentPage, "结束确认 sheet（时长回顾 + 反思备注 + Discard）", 14, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, 946, 2000);
drawEndSheet(palettes.glacier, 946, 2040);

// 画布标题
text(figma.currentPage, "Deeplog — draft v0.8", 24, "SemiBold",
  { r: 0.3, g: 0.3, b: 0.3 }, 0, 40);
text(figma.currentPage, "v0.8：session focus（Ericsson）· Home 本质减法（Ive）· End sheet · 默认 Blue Hour（Rams）",
  13, "Regular", { r: 0.45, g: 0.45, b: 0.45 }, 0, 78);

drawHome(palettes.glacier, 0);
drawHome(palettes.sage, W + 80);
drawTimer(palettes.glacier, (W + 80) * 2);
drawTimer(palettes.sage, (W + 80) * 3);

// Motion Spec 注解（HIG Motion：有目的、可取消、频繁交互不加动效）
const mx = (W + 80) * 4 + 40;
const noteX = (W + 80) * 4 + 40;
const notes = [
  ["Motion Spec（实现规格）", "SemiBold", 16, 1],
  ["", "Regular", 13, 1],
  ["过渡 Home → Timer", "SemiBold", 13, 0.9],
  ["进度环 hero morph（matchedGeometry）", "Regular", 12, 0.75],
  ["spring ≈350ms · Reduce Motion → 交叉淡入", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["计时跳字（每秒）", "SemiBold", 13, 0.9],
  ["不加动画 · monospacedDigit 防抖动", "Regular", 12, 0.75],
  ["环只在开始/暂停/结束状态变化时动画", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["按钮反馈", "SemiBold", 13, 0.9],
  ["按压 scale 0.96 + 轻触觉；可中途取消", "Regular", 12, 0.75],
  ["SF Symbol 播放/暂停 symbolBounce 微动效", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["色彩备注（HIG Color）", "SemiBold", 13, 0.9],
  ["自定义色需提供 light/dark + 增强对比变体", "Regular", 12, 0.75],
  ["禁用颜色单独传达信息（配文字/图形）", "Regular", 12, 0.75],
  ["实现：DesignTokens 补 increased-contrast 变体", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["Tab 圆点呼吸灯（v0.3）", "SemiBold", 13, 0.9],
  ["仅计时运行中 · 跨 Tab 可见会话状态", "Regular", 12, 0.75],
  ["周期 2.4s ease-in-out · opacity 1→0.45→1", "Regular", 12, 0.75],
  ["scale 1→0.92→1 · Reduce Motion → 静态", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["Deep Mode（v0.3）", "SemiBold", 13, 0.9],
  ["环同参数呼吸 = 会话存活可视化 · 屏幕常亮", "Regular", 12, 0.75],
  ["无暂停 · 离开 App 标记中断（无焦虑）", "Regular", 12, 0.75],
  ["真锁机：设置页引导 Guided Access", "Regular", 12, 0.75],
  ["完成时轻触觉 + 静音庆祝（无 confetti）", "Regular", 12, 0.75],
  ["入口：计时页「Deep Mode ›」→ 时长 sheet", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["项目 goal（v0.4）", "SemiBold", 13, 0.9],
  ["Project.goal: String? 可选字段", "Regular", 12, 0.75],
  ["Home 副标题 = goal · 为空则隐藏", "Regular", 12, 0.75],
  ["建项/详情可编辑 · 建议 ≤60 字符", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["主题系统（v0.5）", "SemiBold", 13, 0.9],
  ["8 款 iPhone 配色（2020–2024）× 浅/深", "Regular", 12, 0.75],
  ["每款 = 底色外观 + 低饱和 accent", "Regular", 12, 0.75],
  ["旧值迁移 glacier→Midnight sage→Green", "Regular", 12, 0.75],
  ["设置页网格选择（Settings 批次出稿）", "Regular", 12, 0.75],
  ["", "Regular", 13, 1],
  ["Best minds 裁决（v0.8）", "SemiBold", 13, 0.9],
  ["会话 focus 一行可填可跳过（Ericsson）", "Regular", 12, 0.75],
  ["结束 = sheet：时长回顾+反思+Discard", "Regular", 12, 0.75],
  ["Home 最近卡 → 一行 caption（Ive）", "Regular", 12, 0.75],
  ["默认主题 Blue Hour（Rams）· 分享海报", "Regular", 12, 0.75],
  ["Phase 2 且定调 record for yourself", "Regular", 12, 0.75],
];
let ny = 130;
for (const [s, st, sz, op] of notes) {
  if (s) {
    const t = text(figma.currentPage, s, sz, st, { r: 0.25, g: 0.25, b: 0.25 }, noteX, ny, { opacity: op });
  }
  ny += sz + 10;
}

// 呼吸相位示意（Home 圆点 / Deep Mode 环共用参数）
const demoY = ny + 6;
[1, 0.45, 0.8].forEach((op, i) => {
  const d = figma.createEllipse();
  d.resize(24, 24);
  d.fills = [solid(palettes.glacier.accent, op)];
  figma.currentPage.appendChild(d);
  d.x = noteX + i * 36; d.y = demoY;
});
text(figma.currentPage, "呼吸相位 1 → 0.45 → 1（2.4s 循环）", 11, "Regular",
  { r: 0.35, g: 0.35, b: 0.35 }, noteX + 120, demoY + 6, { opacity: 0.8 });
ny = demoY + 44;
// 注解区淡底（插到最底层，避免盖住文字）
const panel = pill(figma.currentPage, 0, 0, 460, ny - 130 + 20, { type: "SOLID", color: { r: 0.93, g: 0.93, b: 0.9 } }, 16, "motion-spec-panel");
figma.currentPage.insertChild(0, panel);
panel.x = noteX - 24; panel.y = 110;

console.log("DRAFT_V02_DONE");
