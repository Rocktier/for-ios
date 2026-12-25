#!/usr/bin/env python3
"""Regenerate the six md4ai 1.0 UI prototypes (OpenPencil headless).

Usage: python3 generate_prototypes.py

Outputs (in this directory):
  md4ai-prototypes.fig
  01-workbench-home.png  02-reader-proof.png  03-audit-report.png
  04-pack-for-ai.png     05-paywall-ocr-cap.png  06-ipad-split.png  (@2x)

Only OpenPencil's bundled Inter (Regular/Medium/SemiBold/Bold) is used; no
other family can load offline (a fresh process waits ~96s on a blocked
web-font fetch before failing). The eval subprocess therefore gets a dead
local proxy env so that lookup fails fast; export itself needs no network.
Every text node is ASCII-only per MD4AI/HANDOFF.md section 10.3.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ARCH_FIG = HERE.parent / "architecture" / "md4ai-architecture.fig"
OUT_FIG = HERE / "md4ai-prototypes.fig"
OPENPENCIL = (
    os.environ.get("OPENPENCIL")
    or shutil.which("openpencil")
    or str(Path.home() / ".npm-global/bin/openpencil")
)
SHOTS = [
    "01-workbench-home",
    "02-reader-proof",
    "03-audit-report",
    "04-pack-for-ai",
    "05-paywall-ocr-cap",
    "06-ipad-split",
]

BUILD_JS = r'''
const C = {
  paper: '#F1F3F5', card: '#FFFFFF', sink: '#E3E8EE', sink2: '#EDF0F4',
  ink: '#16202B', sub: '#3A4757', faint: '#5C6878', hair: '#DCE2E9',
  accent: '#2B5B9E', accentSoft: '#E6EDF6', accentMid: '#7C99BE', accentPale: '#C3D2E2',
  amber: '#8F5D14', amberSoft: '#F8EEDD', green: '#2E6B4E', greenSoft: '#E3F0E8',
  slate: '#101318', raise: '#1D232D', sinkD: '#090C11',
  moon: '#EDF1F7', subD: '#B4BFCE', faintD: '#98A4B4', accentD: '#6B9AD8', hairD: '#232B36'
};

function rgb(h) {
  return { r: parseInt(h.slice(1, 3), 16) / 255, g: parseInt(h.slice(3, 5), 16) / 255, b: parseInt(h.slice(5, 7), 16) / 255 };
}
function solid(h, a) { return { type: 'SOLID', color: rgb(h), opacity: a === undefined ? 1 : a }; }
function shadow(c, a, y, r) {
  return { type: 'DROP_SHADOW', color: Object.assign(rgb(c), { a: a }), offset: { x: 0, y: y }, radius: r, spread: 0, visible: true, blendMode: 'NORMAL' };
}

function frame(parent, name, x, y, w, h, fill, r, sh) {
  const f = figma.createFrame();
  parent.appendChild(f);
  f.name = name; f.resize(w, h); f.x = x; f.y = y;
  f.fills = fill ? [solid(fill)] : [];
  f.cornerRadius = r || 0;
  f.clipsContent = true;
  if (sh) f.effects = [shadow(sh.c || C.ink, sh.a === undefined ? 0.08 : sh.a, sh.y || 4, sh.r || 18)];
  return f;
}
function rect(parent, x, y, w, h, o) {
  o = o || {};
  const n = figma.createRectangle(); parent.appendChild(n);
  n.name = o.name || 'rect'; n.resize(w, h); n.x = x; n.y = y;
  n.fills = o.fill ? [solid(o.fill, o.opacity)] : [];
  if (o.r) n.cornerRadius = o.r;
  if (o.stroke) {
    n.strokes = [solid(o.stroke, o.strokeOpacity === undefined ? 1 : o.strokeOpacity)];
    n.strokeWeight = o.sw || 1;
    n.strokeAlign = 'INSIDE';
  }
  if (o.shadow) n.effects = [shadow(o.shadow.c || C.ink, o.shadow.a === undefined ? 0.08 : o.shadow.a, o.shadow.y || 4, o.shadow.r || 18)];
  return n;
}
function ellipse(parent, x, y, w, h, o) {
  o = o || {};
  const n = figma.createEllipse(); parent.appendChild(n);
  n.name = o.name || 'dot'; n.resize(w, h); n.x = x; n.y = y;
  n.fills = o.fill ? [solid(o.fill, o.opacity)] : [];
  if (o.stroke) { n.strokes = [solid(o.stroke)]; n.strokeWeight = o.sw || 1; n.strokeAlign = 'INSIDE'; }
  return n;
}
function font(weight) { return { family: 'Inter', style: weight }; }
function T(parent, str, x, y, o) {
  o = o || {};
  const t = figma.createText(); parent.appendChild(t);
  t.fontName = font(o.weight || 'Regular');
  t.fontSize = o.size || 13;
  t.characters = str;
  if (o.ls !== undefined) t.letterSpacing = { unit: 'PIXELS', value: o.ls };
  if (o.lh !== undefined) t.lineHeight = { unit: 'PIXELS', value: o.lh };
  t.fills = [solid(o.color || C.ink, o.a)];
  t.name = o.name || str.slice(0, 30) || 'text';
  if (o.w) {
    t.resize(o.w, 10);
    t.textAutoResize = 'HEIGHT';
    if (o.align) t.textAlignHorizontal = o.align;
  } else {
    t.textAutoResize = 'WIDTH_AND_HEIGHT';
  }
  t.x = x; t.y = y;
  return { n: t, w: t.width, h: t.height };
}
function mw(str, size, weight, ls) {
  const t = figma.createText();
  figma.currentPage.appendChild(t);
  t.fontName = font(weight || 'Medium'); t.fontSize = size || 11; t.characters = str;
  if (ls !== undefined) t.letterSpacing = { unit: 'PIXELS', value: ls };
  t.textAutoResize = 'WIDTH_AND_HEIGHT';
  const w = t.width;
  t.remove();
  return w;
}
function TC(parent, str, cx, y, o) { const r = T(parent, str, 0, y, o); r.n.x = cx - r.w / 2; return r; }
function TR(parent, str, rx, y, o) { const r = T(parent, str, 0, y, o); r.n.x = rx - r.w; return r; }

const ICON = {
  check: '<path d="M4.5 12.5l5 5 10-11"/>',
  'chevron-left': '<path d="M14.5 5l-7 7 7 7"/>',
  'chevron-right': '<path d="M9.5 5l7 7-7 7"/>',
  x: '<path d="M6 6l12 12M18 6L6 18"/>',
  gear: '<path d="M4 6h9M17 6h3M4 12h3M11 12h9M4 18h9M17 18h3"/><circle cx="15" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="15" cy="18" r="2"/>',
  doc: '<path d="M7 3h7l4 4v12a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1z"/><path d="M14 3v4h4"/>',
  scan: '<path d="M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8M16 4h2.5A1.5 1.5 0 0 1 20 5.5V8M20 16v2.5a1.5 1.5 0 0 1-1.5 1.5H16M8 20H5.5A1.5 1.5 0 0 1 4 18.5V16M4 12h16"/>',
  share: '<path d="M12 15V4M8 7.5L12 3.5l4 4M5 13v5.5A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5V13"/>',
  copy: '<rect x="8.5" y="8.5" width="11" height="12" rx="2"/><path d="M15.5 8.5V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h2.5"/>',
  lock: '<rect x="5" y="10.5" width="14" height="9.5" rx="2"/><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3"/>',
  layers: '<path d="M12 3.5l9 4.8-9 4.8-9-4.8 9-4.8z"/><path d="M3.5 12.5L12 17l8.5-4.5"/><path d="M3.5 16.2L12 20.7l8.5-4.5"/>',
  shield: '<path d="M12 3l7 2.8v5.4c0 4.4-2.9 7.4-7 9.3-4.1-1.9-7-4.9-7-9.3V5.8L12 3z"/><path d="M9 12l2.2 2.2L15.4 10"/>',
  'arrow-right': '<path d="M4 12h15M13.5 6.5L19 12l-5.5 5.5"/>',
  'arrow-down': '<path d="M12 4.5v15M6.5 13.5L12 19l5.5-5.5"/>',
  search: '<circle cx="10.5" cy="10.5" r="6"/><path d="M15 15l5 5"/>',
  wifi: '<path d="M2.5 9.5a15 15 0 0 1 19 0"/><path d="M5.8 13.1a10 10 0 0 1 12.4 0"/><path d="M9 16.6a5 5 0 0 1 6 0"/><circle cx="12" cy="19.4" r="1.4" fill="{c}" stroke="none"/>'
};
function icon(parent, name, x, y, size, color, sw) {
  const body = ICON[name].replace(/\{c\}/g, color);
  const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' + size + '" height="' + size + '" viewBox="0 0 24 24" fill="none" stroke="' + color + '" stroke-width="' + (sw || 2) + '" stroke-linecap="round" stroke-linejoin="round">' + body + '</svg>';
  const n = figma.createNodeFromSvg(svg);
  parent.appendChild(n);
  n.x = x; n.y = y;
  n.fills = [];
  n.clipsContent = false;
  n.name = 'icon ' + name;
  return n;
}

function chip(parent, label, x, y, o) {
  o = o || {};
  const size = o.size || 10.5, weight = o.weight || 'SemiBold';
  const ls = o.ls === undefined ? 0.5 : o.ls, padX = o.padX || 9, h = o.h || 24;
  const lh = o.lh || 14;
  const w = mw(label, size, weight, ls) + padX * 2;
  rect(parent, x, y, w, h, { fill: o.fill || C.sink2, r: o.r || 7, stroke: o.stroke, sw: o.sw });
  T(parent, label, x + padX, y + (h - lh) / 2, { size: size, weight: weight, color: o.color || C.sub, lh: lh, ls: ls });
  return w;
}

const PASSES = [
  ['A1', 'Heading hierarchy'],
  ['A3', 'List structure'],
  ['A4', 'Code fence balance'],
  ['A5', 'Repeated headers/footers'],
  ['A6', 'Zero-width chars'],
  ['A7', 'Encoding and mojibake']
];

function statusBar(f, dark) {
  const ink = dark ? C.moon : C.ink;
  T(f, '9:41', 30, 16, { size: 15, weight: 'SemiBold', color: ink, lh: 20 });
  for (let i = 0; i < 4; i++) rect(f, 299 + i * 5, 31 - (4 + i * 2.2), 3, 4 + i * 2.2, { fill: ink, r: 1 });
  icon(f, 'wifi', 326, 15, 20, ink, 2.2);
  rect(f, 350, 17.5, 23, 12, { stroke: ink, sw: 1.2, r: 3.6 });
  rect(f, 352.5, 20, 15.5, 7, { fill: ink, r: 1.8 });
  rect(f, 375.2, 21.3, 2.2, 4.4, { fill: ink, r: 1.1 });
}
function homeBar(f) { rect(f, 129.5, 839, 134, 5, { fill: C.ink, r: 2.5, opacity: 0.22 }); }

function screen01(page, ox) {
  const S = frame(page, '01-workbench-home', ox, 0, 393, 852, C.paper);
  statusBar(S);

  rect(S, 22, 60, 28, 28, { fill: C.accent, r: 8 });
  icon(S, 'doc', 28.5, 66.5, 16, '#FFFFFF', 2.2);
  T(S, 'md4ai', 58, 56, { size: 24, weight: 'Bold', color: C.ink, lh: 30, ls: -0.3 });
  T(S, 'Offline prep for AI', 59, 86, { size: 11.5, weight: 'Medium', color: C.faint, lh: 14, ls: 0.3 });
  rect(S, 335, 58, 36, 36, { fill: C.card, r: 18, stroke: C.hair, sw: 1 });
  icon(S, 'gear', 344, 67, 18, C.sub, 1.8);

  const card = frame(S, 'Paper Drop card', 20, 116, 353, 274, C.card, 22, { a: 0.09, y: 6, r: 22 });
  T(card, 'PAPER DROP', 20, 20, { size: 10.5, weight: 'SemiBold', color: C.accent, lh: 14, ls: 1.1 });
  const tw0 = mw('100% offline', 10.5, 'SemiBold', 0.2);
  const pw = 8 + 12 + 5 + tw0 + 10;
  const px = 353 - 20 - pw;
  rect(card, px, 16, pw, 22, { fill: C.accentSoft, r: 11 });
  icon(card, 'lock', px + 8, 21, 12, C.accent, 2.4);
  T(card, '100% offline', px + 25, 20, { size: 10.5, weight: 'SemiBold', color: C.accent, lh: 14, ls: 0.2 });

  rect(card, 20, 50, 313, 58, { fill: C.accent, r: 16 });
  icon(card, 'doc', 40, 69, 20, '#FFFFFF', 2.1);
  T(card, 'Convert File', 70, 67, { size: 17, weight: 'SemiBold', color: '#FFFFFF', lh: 24 });
  icon(card, 'arrow-right', 291, 70, 18, '#FFFFFF', 2.2);

  rect(card, 20, 120, 313, 52, { fill: C.card, r: 16, stroke: '#C7D3E0', sw: 1.2 });
  icon(card, 'scan', 40, 136, 20, C.accent, 2.0);
  T(card, 'Scan Paper (OCR)', 70, 135, { size: 15, weight: 'SemiBold', color: C.ink, lh: 22 });
  TR(card, '5 pages free', 315, 140, { size: 11, weight: 'Medium', color: C.faint, lh: 14, ls: 0.2 });

  rect(card, 20, 192, 313, 1, { fill: C.hair });
  let cx = 20;
  for (const s of ['PDF', 'DOCX', 'XLSX', 'PPTX']) cx += chip(card, s, cx, 206) + 6;
  cx = 20;
  for (const s of ['CSV', 'TXT', 'MD']) cx += chip(card, s, cx, 236) + 6;

  icon(S, 'lock', 24, 405, 12, C.faint, 2.2);
  T(S, 'Nothing is uploaded. No account, no network.', 42, 402, { size: 12, weight: 'Regular', color: C.faint, lh: 17 });

  T(S, 'Recent', 24, 438, { size: 17, weight: 'SemiBold', color: C.ink, lh: 23 });
  TR(S, 'See all', 369, 444, { size: 12.5, weight: 'Medium', color: C.accent, lh: 16 });

  const list = frame(S, 'Recent list', 20, 470, 353, 216, C.card, 18, { a: 0.06, y: 3, r: 14 });
  const rows = [
    ['Q3-fiscal-report.pdf', 'PDF', '~4,280 tok', '1 to fix', C.amber],
    ['supplier-onboarding.docx', 'DOCX', '~6,840 tok', '7/7', C.green],
    ['quarterly-review.pptx', 'PPTX', '~3,700 tok', '7/7', C.green]
  ];
  rows.forEach((r, i) => {
    const ry = i * 72;
    if (i > 0) rect(list, 16, ry, 321, 1, { fill: C.sink });
    rect(list, 16, ry + 18, 36, 36, { fill: C.accentSoft, r: 10 });
    TC(list, r[1], 34, ry + 29, { size: 9, weight: 'Bold', color: C.accent, lh: 12, ls: 0.3 });
    T(list, r[0], 64, ry + 27, { size: 14.5, weight: 'SemiBold', color: C.ink, lh: 20 });
    TR(list, r[2], 337, ry + 19, { size: 11.5, weight: 'Medium', color: C.sub, lh: 15, ls: 0.35 });
    const sw = mw(r[3], 11.5, 'Medium', 0.2);
    const tx = 337 - sw;
    ellipse(list, tx - 5 - 7, ry + 40, 7, 7, { fill: r[4] });
    T(list, r[3], tx, ry + 36, { size: 11.5, weight: 'Medium', color: r[4], lh: 15, ls: 0.2 });
  });

  const bar = frame(S, 'Pack for AI bar', 20, 758, 353, 60, C.ink, 20, { a: 0.18, y: 8, r: 24 });
  icon(bar, 'layers', 18, 20, 20, '#FFFFFF', 2.0);
  const tTitle = T(bar, 'Pack for AI', 48, 11, { size: 15, weight: 'SemiBold', color: '#FFFFFF', lh: 20 });
  const p1 = 48 + tTitle.w + 8;
  rect(bar, p1, 13, 34, 17, { fill: '#FFFFFF', r: 6, opacity: 0.16 });
  TC(bar, 'PRO', p1 + 17, 15.5, { size: 9, weight: 'Bold', color: '#FFFFFF', lh: 12, ls: 0.9 });
  T(bar, 'Batch merge & token budget', 48, 32, { size: 11, weight: 'Regular', color: C.moon, lh: 14, a: 0.62 });
  icon(bar, 'chevron-right', 317, 22, 16, '#FFFFFF', 2.2);
  homeBar(S);
}

function screen02(page, ox) {
  const S = frame(page, '02-reader-proof', ox, 0, 393, 852, C.paper);
  statusBar(S);

  icon(S, 'chevron-left', 20, 66, 22, C.sub, 2.0);
  TC(S, 'Q3-fiscal-report.pdf', 196.5, 66, { size: 15, weight: 'SemiBold', color: C.ink, lh: 22 });
  rect(S, 305, 59, 32, 32, { fill: C.card, r: 16, stroke: C.hair, sw: 1 });
  icon(S, 'share', 314, 68, 14, C.sub, 2.0);
  rect(S, 341, 59, 32, 32, { fill: C.card, r: 16, stroke: C.hair, sw: 1 });
  icon(S, 'copy', 350, 68, 14, C.sub, 2.0);

  rect(S, 98.5, 102, 196, 38, { fill: C.sink, r: 12 });
  rect(S, 102.5, 106, 94, 30, { fill: C.card, r: 9, shadow: { a: 0.10, y: 1, r: 4 } });
  TC(S, 'Rendered', 149.5, 113, { size: 13, weight: 'SemiBold', color: C.ink, lh: 18 });
  TC(S, 'Markdown', 245.5, 113, { size: 13, weight: 'Medium', color: C.faint, lh: 18 });
  TC(S, '12 pages  /  3 tables  /  7 headings', 196.5, 152, { size: 11.5, weight: 'Medium', color: C.faint, lh: 16, ls: 0.3 });

  const doc = frame(S, 'Rendered page', 16, 180, 361, 518, C.card, 20, { a: 0.07, y: 4, r: 18 });
  const L = 20, W = 321;
  T(doc, 'FINANCE / Q3', L, 22, { size: 10, weight: 'SemiBold', color: C.accent, lh: 14, ls: 1.0 });
  T(doc, 'Q3 Operating Review', L, 42, { size: 23, weight: 'Bold', color: C.ink, lh: 30, ls: -0.2 });
  T(doc, 'Revenue grew 18% quarter over quarter, led by enterprise renewals and a strong close in Asia Pacific.', L, 80, { size: 14.5, weight: 'Regular', color: C.sub, lh: 22, w: W });
  T(doc, 'Revenue by region', L, 162, { size: 17, weight: 'SemiBold', color: C.ink, lh: 24 });

  const ty = 196;
  T(doc, 'REGION', L, ty + 10, { size: 10.5, weight: 'SemiBold', color: C.faint, lh: 14, ls: 0.8 });
  TR(doc, 'Q2', L + 196, ty + 10, { size: 10.5, weight: 'SemiBold', color: C.faint, lh: 14, ls: 0.8 });
  TR(doc, 'Q3', L + 258, ty + 10, { size: 10.5, weight: 'SemiBold', color: C.faint, lh: 14, ls: 0.8 });
  TR(doc, 'CHANGE', L + 321, ty + 10, { size: 10.5, weight: 'SemiBold', color: C.faint, lh: 14, ls: 0.8 });
  rect(doc, L, ty + 32, W, 1, { fill: '#D3DBE4' });
  const trows = [
    ['North America', '12.4M', '14.6M', '+18%'],
    ['Europe', '8.1M', '9.0M', '+11%'],
    ['Asia Pacific', '5.3M', '6.8M', '+28%']
  ];
  trows.forEach((r, i) => {
    const ry = ty + 32 + i * 38;
    T(doc, r[0], L, ry + 10, { size: 13.5, weight: 'Medium', color: C.ink, lh: 19 });
    TR(doc, r[1], L + 196, ry + 11, { size: 13, weight: 'Regular', color: C.sub, lh: 17, ls: 0.3 });
    TR(doc, r[2], L + 258, ry + 11, { size: 13, weight: 'Medium', color: C.ink, lh: 17, ls: 0.3 });
    TR(doc, r[3], L + 321, ry + 11, { size: 13, weight: 'SemiBold', color: C.green, lh: 17, ls: 0.3 });
    if (i < trows.length - 1) rect(doc, L, ry + 38, W, 1, { fill: '#EDF0F4' });
  });

  T(doc, 'Machine-readable summary', L, 360, { size: 17, weight: 'SemiBold', color: C.ink, lh: 24 });
  rect(doc, L, 394, W, 98, { fill: C.sink, r: 12 });
  const code = ['{ "region": "NA", "growth": 0.18 }', '{ "region": "EU", "growth": 0.11 }', '{ "region": "APAC", "growth": 0.28 }'];
  code.forEach((ln, i) => T(doc, ln, L + 14, 410 + i * 20, { size: 12.5, weight: 'Medium', color: C.ink, lh: 18, ls: 0.2 }));

  const tb = frame(S, 'Proof toolbar', 16, 744, 361, 64, C.card, 20, { a: 0.16, y: 10, r: 28 });
  T(tb, 'EST. TOKENS', 16, 14, { size: 8.5, weight: 'SemiBold', color: C.faint, lh: 12, ls: 0.9 });
  T(tb, '~4,280 tok', 16, 27, { size: 13, weight: 'SemiBold', color: C.ink, lh: 18, ls: 0.35 });
  const bw = 112, bx = 361 - 12 - bw;
  const itw = mw('1 issue', 12, 'Medium', 0.2);
  const iw = 9 + 7 + 5 + itw + 10;
  const ix = bx - 10 - iw;
  rect(tb, ix, 18, iw, 28, { fill: C.amberSoft, r: 14 });
  ellipse(tb, ix + 9, 28.5, 7, 7, { fill: C.amber });
  T(tb, '1 issue', ix + 21, 24, { size: 12, weight: 'Medium', color: C.amber, lh: 16, ls: 0.2 });
  rect(tb, bx, 10, bw, 44, { fill: C.accent, r: 14 });
  icon(tb, 'copy', bx + 15, 24, 15, '#FFFFFF', 2.1);
  T(tb, 'Copy MD', bx + 36, 23, { size: 14, weight: 'SemiBold', color: '#FFFFFF', lh: 18 });
  homeBar(S);
}

function screen03(page, ox) {
  const S = frame(page, '03-audit-report', ox, 0, 393, 852, C.paper);
  statusBar(S);

  icon(S, 'chevron-left', 20, 66, 22, C.sub, 2.0);
  TC(S, 'Audit Report', 196.5, 66, { size: 15, weight: 'SemiBold', color: C.ink, lh: 22 });
  icon(S, 'share', 349, 69, 18, C.sub, 2.0);

  T(S, 'AI-READINESS AUDIT', 24, 106, { size: 10, weight: 'SemiBold', color: C.accent, lh: 14, ls: 1.1 });
  T(S, '6 of 7 checks passed', 24, 124, { size: 24, weight: 'Bold', color: C.ink, lh: 32, ls: -0.2 });

  const atw = mw('1 safe fix ready', 12, 'SemiBold', 0.2);
  const aw = 10 + 7 + 6 + atw + 12;
  rect(S, 24, 166, aw, 28, { fill: C.amberSoft, r: 14 });
  ellipse(S, 34, 176.5, 7, 7, { fill: C.amber });
  T(S, '1 safe fix ready', 47, 172, { size: 12, weight: 'SemiBold', color: C.amber, lh: 16, ls: 0.2 });

  const tx0 = 369 - (7 * 8 + 6 * 4);
  for (let i = 0; i < 7; i++) rect(S, tx0 + i * 12, 168, 8, 22, { fill: i === 1 ? C.amber : C.green, r: 4 });

  icon(S, 'doc', 24, 208, 14, C.faint, 2.0);
  T(S, 'Q3-fiscal-report.pdf', 44, 205, { size: 12, weight: 'Medium', color: C.sub, lh: 17 });
  TR(S, 'A1-A7 rules', 369, 206, { size: 11.5, weight: 'Medium', color: C.faint, lh: 16, ls: 0.2 });

  T(S, 'NEEDS A FIX', 24, 238, { size: 10, weight: 'SemiBold', color: C.amber, lh: 14, ls: 1.1 });

  const pcard = frame(S, 'Issue card A2', 20, 256, 353, 308, C.card, 18, { a: 0.08, y: 5, r: 18 });
  const bar = rect(pcard, 0, 0, 4, 308, { fill: C.amber });
  rect(pcard, 20, 18, 30, 22, { fill: C.sink, r: 6 });
  TC(pcard, 'A2', 35, 21, { size: 11, weight: 'SemiBold', color: C.ink, lh: 16 });
  T(pcard, 'Table column mismatch', 58, 19, { size: 15, weight: 'SemiBold', color: C.ink, lh: 20 });
  const fw = mw('Fail', 11.5, 'Medium', 0.2);
  ellipse(pcard, 335 - fw - 5 - 7, 25.5, 7, 7, { fill: C.amber });
  TR(pcard, 'Fail', 335, 21, { size: 11.5, weight: 'Medium', color: C.amber, lh: 16, ls: 0.2 });
  T(pcard, 'Line 2 has 3 cells; header defines 4. Safe fix pads the missing cell.', 20, 48, { size: 12.5, weight: 'Regular', color: C.sub, lh: 18, w: 315 });

  T(pcard, 'BEFORE', 20, 98, { size: 9.5, weight: 'SemiBold', color: C.amber, lh: 13, ls: 1.0 });
  TR(pcard, '3 cells / 4 columns', 335, 97, { size: 10.5, weight: 'Medium', color: C.amber, lh: 14, ls: 0.2 });
  rect(pcard, 20, 116, 315, 32, { fill: C.amberSoft, r: 8 });
  rect(pcard, 20, 116, 3, 32, { fill: C.amber, r: 1.5 });
  T(pcard, '| --- | --- | --- |', 32, 124, { size: 12, weight: 'Medium', color: C.ink, lh: 17, ls: 0.4 });
  icon(pcard, 'arrow-down', 169.5, 154, 16, C.amber, 2.0);
  T(pcard, 'AFTER', 20, 178, { size: 9.5, weight: 'SemiBold', color: C.green, lh: 13, ls: 1.0 });
  TR(pcard, '4 cells / 4 columns', 335, 177, { size: 10.5, weight: 'Medium', color: C.green, lh: 14, ls: 0.2 });
  rect(pcard, 20, 196, 315, 32, { fill: C.greenSoft, r: 8 });
  rect(pcard, 20, 196, 3, 32, { fill: C.green, r: 1.5 });
  T(pcard, '| --- | --- | --- | --- |', 32, 204, { size: 12, weight: 'Medium', color: C.ink, lh: 17, ls: 0.4 });

  rect(pcard, 20, 242, 315, 48, { fill: C.accent, r: 14 });
  const bw1 = mw('Apply Safe Fixes', 15, 'SemiBold', 0);
  const gw = 16 + 8 + bw1 + 8 + 36;
  const gx = 20 + (315 - gw) / 2;
  icon(pcard, 'check', gx, 258, 16, '#FFFFFF', 2.4);
  T(pcard, 'Apply Safe Fixes', gx + 24, 256, { size: 15, weight: 'SemiBold', color: '#FFFFFF', lh: 20 });
  const ppx = gx + 24 + bw1 + 8;
  rect(pcard, ppx, 258, 36, 18, { fill: '#FFFFFF', r: 6, opacity: 0.2 });
  TC(pcard, 'PRO', ppx + 18, 261, { size: 9, weight: 'Bold', color: '#FFFFFF', lh: 12, ls: 0.8 });

  T(S, 'PASSED', 24, 586, { size: 10, weight: 'SemiBold', color: C.faint, lh: 14, ls: 1.1 });
  TR(S, '6 of 7 checks clean', 369, 585, { size: 11.5, weight: 'Medium', color: C.faint, lh: 16, ls: 0.2 });
  const plist = frame(S, 'Passed checks', 20, 606, 353, 206, C.card, 18, { a: 0.06, y: 4, r: 16 });
  const passes = PASSES;
  passes.forEach((p, i) => {
    const ry = 2 + i * 34;
    ellipse(plist, 16, ry + 9, 16, 16, { fill: C.greenSoft });
    icon(plist, 'check', 19, ry + 12, 10, C.green, 3.0);
    T(plist, p[0], 42, ry + 9, { size: 10.5, weight: 'SemiBold', color: C.faint, lh: 15, ls: 0.3 });
    T(plist, p[1], 68, ry + 8, { size: 13, weight: 'Medium', color: C.ink, lh: 18 });
    TR(plist, 'Pass', 337, ry + 9, { size: 11.5, weight: 'Medium', color: C.green, lh: 16, ls: 0.2 });
    if (i < passes.length - 1) rect(plist, 16, ry + 33.5, 321, 1, { fill: '#EEF1F4' });
  });
  homeBar(S);
}

function screen04(page, ox) {
  const S = frame(page, '04-pack-for-ai', ox, 0, 393, 852, C.paper);
  statusBar(S);

  icon(S, 'chevron-left', 20, 66, 22, C.sub, 2.0);
  TC(S, 'Pack for AI', 196.5, 66, { size: 15, weight: 'SemiBold', color: C.ink, lh: 22 });
  rect(S, 335, 64, 38, 24, { fill: C.accentSoft, r: 8 });
  TC(S, 'PRO', 354, 68, { size: 9.5, weight: 'Bold', color: C.accent, lh: 14, ls: 0.9 });

  const bud = frame(S, 'Context budget', 20, 106, 353, 134, C.card, 20, { a: 0.08, y: 5, r: 20 });
  T(bud, 'CONTEXT BUDGET', 20, 18, { size: 10, weight: 'SemiBold', color: C.faint, lh: 14, ls: 1.0 });
  const fpw = 24 + mw('3 files', 11, 'Medium', 0.2);
  rect(bud, 333 - fpw, 14, fpw, 24, { fill: C.sink2, r: 12 });
  TC(bud, '3 files', 333 - fpw / 2, 18, { size: 11, weight: 'Medium', color: C.sub, lh: 16, ls: 0.2 });
  T(bud, '~14,820 tokens', 20, 40, { size: 25, weight: 'Bold', color: C.ink, lh: 32, ls: -0.2 });
  T(bud, 'Approx. estimate. Leaves room in a 200k window.', 20, 76, { size: 11.5, weight: 'Regular', color: C.faint, lh: 16 });
  const segs = [[89, C.accent], [143, C.accentMid], [77, C.accentPale]];
  let sx = 20;
  for (const seg of segs) { rect(bud, sx, 100, seg[0], 12, { fill: seg[1], r: 3 }); sx += seg[0] + 2; }

  T(S, 'FILES IN PACK', 24, 260, { size: 10, weight: 'SemiBold', color: C.faint, lh: 14, ls: 1.1 });
  TR(S, 'Reorder or uncheck to exclude', 369, 259, { size: 10.5, weight: 'Medium', color: C.faint, lh: 15, ls: 0.2 });
  const flist = frame(S, 'Pack files', 20, 280, 353, 248, C.card, 18, { a: 0.06, y: 4, r: 16 });
  const files = [
    ['Q3-fiscal-report.pdf', 'PDF', '12 pages', '~4,280 tok', true],
    ['supplier-onboarding.docx', 'DOCX', '8 pages', '~6,840 tok', true],
    ['quarterly-review.pptx', 'PPTX', '24 slides', '~3,700 tok', true],
    ['appendix-notes.md', 'MD', '4 pages', '~2,310 tok', false]
  ];
  files.forEach((f0, i) => {
    const ry = i * 62;
    const dim = !f0[4];
    if (i > 0) rect(flist, 0, ry, 353, 1, { fill: '#EEF1F4' });
    for (let dx = 0; dx < 2; dx++) for (let dy = 0; dy < 3; dy++) ellipse(flist, 14 + dx * 5, ry + 26 + dy * 5, 2.2, 2.2, { fill: '#A6B1BF' });
    if (f0[4]) {
      rect(flist, 30, ry + 20, 22, 22, { fill: C.accent, r: 7 });
      icon(flist, 'check', 34, ry + 24, 14, '#FFFFFF', 3.0);
    } else {
      rect(flist, 30, ry + 20, 22, 22, { fill: C.card, r: 7, stroke: '#C3CDD9', sw: 1.6 });
    }
    T(flist, f0[0], 64, ry + 11, { size: 13.5, weight: 'SemiBold', color: dim ? '#8A95A3' : C.ink, lh: 18 });
    T(flist, f0[1] + '  /  ' + f0[2], 64, ry + 32, { size: 10.5, weight: 'Medium', color: dim ? '#9AA5B2' : C.faint, lh: 14, ls: 0.25 });
    TR(flist, f0[3], 337, ry + 13, { size: 11.5, weight: 'Medium', color: dim ? '#9AA5B2' : C.sub, lh: 16, ls: 0.35 });
  });

  T(S, 'WRAPPER FORMAT', 24, 548, { size: 10, weight: 'SemiBold', color: C.faint, lh: 14, ls: 1.1 });
  rect(S, 20, 568, 353, 46, { fill: C.sink, r: 13 });
  const segW = 115;
  rect(S, 24, 572, segW, 38, { fill: C.card, r: 10, shadow: { a: 0.10, y: 1, r: 4 } });
  TC(S, 'XML <doc>', 24 + segW / 2, 582, { size: 12.5, weight: 'SemiBold', color: C.ink, lh: 18 });
  TC(S, 'MD Headings', 24 + segW + segW / 2, 582, { size: 12.5, weight: 'Medium', color: C.faint, lh: 18 });
  TC(S, 'Plain Divider', 24 + segW * 2 + segW / 2, 582, { size: 12.5, weight: 'Medium', color: C.faint, lh: 18 });

  rect(S, 20, 626, 353, 58, { fill: C.card, r: 13, stroke: C.hair, sw: 1 });
  T(S, '<document source="Q3-fiscal-report.pdf">', 34, 638, { size: 10.5, weight: 'Medium', color: C.accent, lh: 15, ls: 0.2 });
  T(S, '# Q3 Operating Review', 34, 656, { size: 10.5, weight: 'Medium', color: C.faint, lh: 15, ls: 0.2 });

  TC(S, 'Written to Files. Nothing leaves this device.', 196.5, 724, { size: 11, weight: 'Medium', color: C.faint, lh: 15, ls: 0.2 });
  rect(S, 20, 752, 353, 58, { fill: C.accent, r: 16, shadow: { c: C.accent, a: 0.28, y: 8, r: 18 } });
  icon(S, 'share', 42, 772, 18, '#FFFFFF', 2.2);
  T(S, 'Export context.md', 70, 769, { size: 16, weight: 'SemiBold', color: '#FFFFFF', lh: 24 });
  homeBar(S);
}

function screen05(page, ox) {
  const S = frame(page, '05-paywall-ocr-cap', ox, 0, 393, 852, C.paper);
  statusBar(S);

  rect(S, 20, 58, 36, 36, { fill: C.card, r: 18, stroke: C.hair, sw: 1 });
  icon(S, 'x', 30, 68, 16, C.sub, 2.2);
  TR(S, 'Restore', 373, 66, { size: 13, weight: 'Medium', color: C.accent, lh: 20 });

  const hero = frame(S, 'OCR compare', 20, 108, 353, 268, C.card, 22, { a: 0.09, y: 6, r: 22 });
  T(hero, 'PAGES 1-5', 18, 20, { size: 9.5, weight: 'SemiBold', color: C.green, lh: 13, ls: 1.0 });
  const thumb = (x, y, accent) => {
    rect(hero, x, y, 42, 54, { fill: C.card, r: 6, stroke: '#D2DAE3', sw: 1, shadow: { c: C.ink, a: 0.08, y: 1, r: 3 } });
    rect(hero, x + 7, y + 8, 16, 2.8, { fill: accent ? C.accent : C.ink, r: 1.4, opacity: 0.85 });
    rect(hero, x + 7, y + 16, 28, 2.2, { fill: '#A9B4C2', r: 1.1 });
    rect(hero, x + 7, y + 21, 28, 2.2, { fill: '#A9B4C2', r: 1.1 });
    rect(hero, x + 7, y + 26, 19, 2.2, { fill: '#A9B4C2', r: 1.1 });
    rect(hero, x + 7, y + 35, 28, 11, { fill: C.sink2, r: 2.5 });
    rect(hero, x + 10, y + 38, 9, 1.8, { fill: '#B9C3CF', r: 0.9 });
    rect(hero, x + 22, y + 38, 9, 1.8, { fill: '#B9C3CF', r: 0.9 });
    rect(hero, x + 10, y + 42, 9, 1.8, { fill: '#B9C3CF', r: 0.9 });
    rect(hero, x + 22, y + 42, 9, 1.8, { fill: '#B9C3CF', r: 0.9 });
  };
  thumb(18, 40, true);
  thumb(68, 40, false);
  thumb(118, 40, false);
  thumb(43, 102, false);
  thumb(93, 102, false);

  rect(hero, 178, 22, 1, 146, { fill: '#E7ECF1' });
  T(hero, 'PAGES 6-42', 191, 20, { size: 9.5, weight: 'SemiBold', color: C.faint, lh: 13, ls: 1.0 });
  rect(hero, 198, 52, 88, 92, { fill: '#ECF0F3', r: 10, stroke: '#E1E7ED', sw: 1 });
  rect(hero, 208, 46, 88, 92, { fill: '#F4F6F8', r: 10, stroke: '#E1E7ED', sw: 1 });
  rect(hero, 218, 40, 88, 92, { fill: C.card, r: 10, stroke: '#D2DAE3', sw: 1, shadow: { c: C.ink, a: 0.08, y: 2, r: 6 } });
  const blurBars = [[12, 14, 58], [12, 27, 50], [12, 40, 62], [12, 53, 40], [12, 66, 56], [12, 79, 34]];
  blurBars.forEach((b) => rect(hero, 218 + b[0], 40 + b[1], b[2], 5.5, { fill: '#D3DBE3', r: 2.75 }));
  ellipse(hero, 240, 63, 44, 44, { fill: C.card });
  ellipse(hero, 243, 66, 38, 38, { fill: C.accent });
  icon(hero, 'lock', 253, 76, 18, '#FFFFFF', 2.4);
  const upw = 24 + mw('Unlocked with Pro', 10.5, 'SemiBold', 0.2);
  rect(hero, 262 - upw / 2, 146, upw, 22, { fill: C.accentSoft, r: 11 });
  TC(hero, 'Unlocked with Pro', 262, 150, { size: 10.5, weight: 'SemiBold', color: C.accent, lh: 14, ls: 0.2 });

  rect(hero, 18, 184, 317, 66, { fill: C.sink2, r: 14 });
  const fchips = ['PDF', 'DOCX', 'PPTX'];
  const cws = fchips.map((s) => mw(s, 9.5, 'Bold', 0.4) + 16);
  const outW = 122, gaps = 4;
  const total = cws.reduce((a, b) => a + b, 0) + gaps * 2 + 8 + 16 + 8 + outW;
  let fx = 18 + (317 - total) / 2;
  const fy = 205;
  fchips.forEach((s, i) => {
    rect(hero, fx, fy, cws[i], 24, { fill: C.card, r: 7, stroke: C.hair, sw: 1 });
    TC(hero, s, fx + cws[i] / 2, fy + 6, { size: 9.5, weight: 'Bold', color: C.sub, lh: 13, ls: 0.4 });
    fx += cws[i] + gaps;
  });
  icon(hero, 'arrow-right', fx + 4, fy + 4, 16, C.accent, 2.2);
  fx += 4 + 16 + 8;
  rect(hero, fx, fy - 8, outW, 40, { fill: C.card, r: 10, stroke: '#C7D3E0', sw: 1 });
  icon(hero, 'doc', fx + 10, fy + 4, 14, C.accent, 2.2);
  T(hero, 'context.md', fx + 30, fy - 3, { size: 11.5, weight: 'SemiBold', color: C.ink, lh: 14 });
  T(hero, '~14.8k tok', fx + 30, fy + 12, { size: 9.5, weight: 'Medium', color: C.faint, lh: 11, ls: 0.3 });

  const benefits = [
    ['scan', 'Unlimited OCR', 'Recognize every page, not just the first five.'],
    ['layers', 'Batch Pack & Token Budget', 'Merge files into one context.md + token estimate.'],
    ['shield', 'Full Audit & One-Click Fix', 'All A1-A7 checks, issue jump, and safe fixes.']
  ];
  benefits.forEach((b, i) => {
    const by = 392 + i * 58;
    rect(S, 24, by + 2, 34, 34, { fill: C.accentSoft, r: 10 });
    icon(S, b[0], 32, by + 10, 18, C.accent, 2.0);
    T(S, b[1], 70, by + 1, { size: 14.5, weight: 'SemiBold', color: C.ink, lh: 20 });
    T(S, b[2], 70, by + 22, { size: 11.5, weight: 'Regular', color: C.faint, lh: 16 });
  });

  const pw2 = mw('$9.99', 30, 'Bold', -0.2);
  const ow = mw('one-time purchase', 12.5, 'Medium', 0.2);
  const gapP = 10;
  const gx2 = 196.5 - (pw2 + gapP + ow) / 2;
  T(S, '$9.99', gx2, 598, { size: 30, weight: 'Bold', color: C.ink, lh: 38, ls: -0.2 });
  T(S, 'one-time purchase', gx2 + pw2 + gapP, 610, { size: 12.5, weight: 'Medium', color: C.faint, lh: 16, ls: 0.2 });
  TC(S, 'Free stays free: single-file conversion and 5-page OCR.', 196.5, 644, { size: 11.5, weight: 'Medium', color: C.faint, lh: 16, ls: 0.1 });

  rect(S, 20, 676, 353, 56, { fill: C.accent, r: 16, shadow: { c: C.accent, a: 0.28, y: 8, r: 18 } });
  TC(S, 'Buy Once', 196.5, 693, { size: 17, weight: 'SemiBold', color: '#FFFFFF', lh: 22 });
  TC(S, 'No subscription / 100% offline / Mac coming free in 1.1', 196.5, 748, { size: 11, weight: 'Medium', color: C.faint, lh: 15, ls: 0.1 });
  homeBar(S);
}

function screen06(page, ox, oy) {
  const S = frame(page, '06-ipad-split', ox, oy, 1024, 768, C.paper);
  T(S, '9:41', 24, 4, { size: 12, weight: 'SemiBold', color: C.ink, lh: 16 });
  for (let i = 0; i < 4; i++) rect(S, 924 + i * 5, 16 - (3 + i * 2), 3, 3 + i * 2, { fill: C.ink, r: 1 });
  icon(S, 'wifi', 950, 4, 16, C.ink, 2.4);
  rect(S, 976, 6, 22, 11, { stroke: C.ink, sw: 1.1, r: 3.4 });
  rect(S, 978.5, 8.5, 15, 6, { fill: C.ink, r: 1.6 });
  rect(S, 1000.2, 9.5, 2, 4, { fill: C.ink, r: 1 });

  // Sidebar
  const side = frame(S, 'Sidebar', 0, 24, 228, 744, C.card, 0);
  rect(S, 227, 24, 1, 744, { fill: C.hair });
  rect(side, 16, 14, 24, 24, { fill: C.accent, r: 7 });
  icon(side, 'doc', 21, 19, 14, '#FFFFFF', 2.4);
  T(side, 'md4ai', 48, 10, { size: 18, weight: 'Bold', color: C.ink, lh: 24, ls: -0.2 });
  icon(side, 'gear', 194, 17, 18, C.sub, 1.8);
  rect(side, 16, 52, 196, 32, { fill: C.sink2, r: 10 });
  icon(side, 'search', 26, 61, 14, C.faint, 2.2);
  T(side, 'Search files', 46, 60, { size: 12, weight: 'Regular', color: C.faint, lh: 16 });

  T(side, 'FORMATS', 16, 100, { size: 9, weight: 'SemiBold', color: C.faint, lh: 12, ls: 1.0 });
  let fx2 = 16;
  ['All', 'PDF', 'DOCX', 'XLSX'].forEach((s, i) => {
    const tw = mw(s, 10, 'SemiBold', 0.4) + 16;
    rect(side, fx2, 118, tw, 24, { fill: i === 0 ? C.accent : C.sink2, r: 7 });
    T(side, s, fx2 + 8, 123, { size: 10, weight: 'SemiBold', color: i === 0 ? '#FFFFFF' : C.sub, lh: 14, ls: 0.4 });
    fx2 += tw + 6;
  });
  fx2 = 16;
  ['PPTX', 'CSV', 'TXT', 'MD'].forEach((s) => {
    const tw = mw(s, 10, 'SemiBold', 0.4) + 16;
    rect(side, fx2, 148, tw, 24, { fill: C.sink2, r: 7 });
    T(side, s, fx2 + 8, 153, { size: 10, weight: 'SemiBold', color: C.sub, lh: 14, ls: 0.4 });
    fx2 += tw + 6;
  });

  T(side, 'FILES', 16, 190, { size: 9, weight: 'SemiBold', color: C.faint, lh: 12, ls: 1.0 });
  TR(side, '6', 212, 189, { size: 10, weight: 'SemiBold', color: C.faint, lh: 13 });
  const sfiles = [
    ['Q3-fiscal-report.pdf', 'PDF', '12 pages / ~4,280 tok', true],
    ['supplier-onboarding.docx', 'DOCX', '8 pages / ~6,840 tok', false],
    ['quarterly-review.pptx', 'PPTX', '24 slides / ~3,700 tok', false],
    ['appendix-notes.md', 'MD', '4 pages / ~2,310 tok', false],
    ['board-minutes.pdf', 'PDF', '6 pages / ~1,940 tok', false],
    ['vendor-terms.docx', 'DOCX', '3 pages / ~860 tok', false]
  ];
  sfiles.forEach((sf, i) => {
    const ry = 208 + i * 50;
    if (sf[3]) {
      rect(side, 8, ry, 212, 46, { fill: C.accentSoft, r: 10 });
      rect(side, 8, ry + 11, 3, 24, { fill: C.accent, r: 1.5 });
    }
    const tx0 = sf[3] ? 20 : 16;
    rect(side, tx0, ry + 9, 28, 28, { fill: sf[3] ? C.accent : C.sink2, r: 8 });
    TC(side, sf[1], tx0 + 14, ry + 17, { size: 7.5, weight: 'Bold', color: sf[3] ? '#FFFFFF' : C.sub, lh: 10, ls: 0.2 });
    const nx = tx0 + 36;
    T(side, sf[0], nx, ry + 5, { size: 11.5, weight: 'SemiBold', color: C.ink, lh: 16 });
    T(side, sf[2], nx, ry + 23, { size: 10.5, weight: 'Regular', color: C.faint, lh: 14 });
  });

  T(side, 'APPEARANCE', 16, 622, { size: 9, weight: 'SemiBold', color: C.faint, lh: 12, ls: 1.0 });
  rect(side, 16, 640, 112, 30, { fill: C.sink, r: 9 });
  rect(side, 19, 643, 53, 24, { fill: C.card, r: 7, shadow: { a: 0.10, y: 1, r: 3 } });
  TC(side, 'Light', 45.5, 648, { size: 10.5, weight: 'SemiBold', color: C.ink, lh: 14 });
  TC(side, 'Dark', 98.5, 648, { size: 10.5, weight: 'Medium', color: C.faint, lh: 14 });

  rect(side, 16, 688, 196, 46, { fill: C.sink2, r: 12 });
  icon(side, 'lock', 28, 702, 16, C.accent, 2.2);
  T(side, '100% offline', 52, 695, { size: 11.5, weight: 'SemiBold', color: C.ink, lh: 15 });
  T(side, 'No network access', 52, 712, { size: 10.5, weight: 'Regular', color: C.faint, lh: 14 });

  // Middle toolbar
  rect(S, 228, 24, 496, 48, { fill: C.card });
  rect(S, 228, 71.5, 496, 1, { fill: C.hair });
  T(S, 'Q3-fiscal-report.pdf', 244, 30, { size: 13.5, weight: 'SemiBold', color: C.ink, lh: 18 });
  T(S, '12 pages / PDF text layer', 244, 49, { size: 10.5, weight: 'Regular', color: C.faint, lh: 13 });
  rect(S, 444, 33, 192, 30, { fill: C.sink, r: 9 });
  rect(S, 509, 36, 62, 24, { fill: C.card, r: 7, shadow: { a: 0.10, y: 1, r: 3 } });
  TC(S, 'Rendered', 478, 41, { size: 11, weight: 'Medium', color: C.faint, lh: 14 });
  TC(S, 'Split', 540, 41, { size: 11, weight: 'SemiBold', color: C.ink, lh: 14 });
  TC(S, 'Markdown', 602, 41, { size: 11, weight: 'Medium', color: C.faint, lh: 14 });
  rect(S, 646, 33, 30, 30, { fill: C.card, r: 15, stroke: C.hair, sw: 1 });
  icon(S, 'share', 654, 41, 14, C.sub, 2.0);
  rect(S, 680, 33, 30, 30, { fill: C.card, r: 15, stroke: C.hair, sw: 1 });
  icon(S, 'copy', 688, 41, 14, C.sub, 2.0);

  // Left pane: rendered
  const lp = frame(S, 'Rendered pane', 228, 72, 248, 696, C.card, 0);
  T(lp, 'RENDERED', 16, 9, { size: 9, weight: 'SemiBold', color: C.faint, lh: 12, ls: 1.0 });
  rect(lp, 0, 28, 248, 1, { fill: C.hair });
  T(lp, 'FINANCE / Q3', 16, 44, { size: 9, weight: 'SemiBold', color: C.accent, lh: 12, ls: 0.9 });
  T(lp, 'Q3 Operating Review', 16, 62, { size: 17, weight: 'Bold', color: C.ink, lh: 22, ls: -0.1 });
  T(lp, 'Revenue grew 18% quarter over quarter, led by enterprise renewals and a strong close in Asia Pacific.', 16, 94, { size: 11.5, weight: 'Regular', color: C.sub, lh: 17, w: 216 });
  T(lp, 'Revenue by region', 16, 160, { size: 12.5, weight: 'SemiBold', color: C.ink, lh: 17 });
  const mty = 186;
  T(lp, 'REGION', 16, mty + 8, { size: 8.5, weight: 'SemiBold', color: C.faint, lh: 11, ls: 0.7 });
  TR(lp, 'Q2', 172, mty + 8, { size: 8.5, weight: 'SemiBold', color: C.faint, lh: 11, ls: 0.7 });
  TR(lp, 'Q3', 232, mty + 8, { size: 8.5, weight: 'SemiBold', color: C.faint, lh: 11, ls: 0.7 });
  rect(lp, 16, mty + 25, 216, 1, { fill: '#D3DBE4' });
  const mrows = [['North America', '12.4M', '14.6M'], ['Europe', '8.1M', '9.0M'], ['Asia Pacific', '5.3M', '6.8M']];
  mrows.forEach((r, i) => {
    const ry = mty + 25 + i * 28;
    T(lp, r[0], 16, ry + 7, { size: 11.5, weight: 'Medium', color: C.ink, lh: 15 });
    TR(lp, r[1], 172, ry + 8, { size: 11, weight: 'Regular', color: C.sub, lh: 14, ls: 0.2 });
    TR(lp, r[2], 232, ry + 8, { size: 11, weight: 'Medium', color: C.ink, lh: 14, ls: 0.2 });
    if (i < 2) rect(lp, 16, ry + 28, 216, 1, { fill: '#EDF0F4' });
  });
  T(lp, 'Machine-readable summary', 16, 312, { size: 12.5, weight: 'SemiBold', color: C.ink, lh: 17 });
  rect(lp, 16, 338, 216, 74, { fill: C.sink, r: 10 });
  const mcode = ['{ "region": "NA", "growth": 0.18 }', '{ "region": "EU", "growth": 0.11 }', '{ "region": "APAC", "growth": 0.28 }'];
  mcode.forEach((ln, i) => T(lp, ln, 26, 348 + i * 17, { size: 9.5, weight: 'Medium', color: C.ink, lh: 13, ls: 0.2 }));
  T(lp, 'Regional notes', 16, 430, { size: 12.5, weight: 'SemiBold', color: C.ink, lh: 17 });
  let yy = 455;
  const bullets = [
    'Renewals up 22% in North America; two new logos signed.',
    'Europe held steady; margin up 1.4 points.',
    'Asia Pacific added two enterprise deals.'
  ];
  bullets.forEach((bstr) => {
    ellipse(lp, 19, yy + 6.5, 4, 4, { fill: C.faint });
    const r = T(lp, bstr, 32, yy, { size: 11.5, weight: 'Regular', color: C.sub, lh: 17, w: 196 });
    yy += r.h + 8;
  });
  icon(lp, 'lock', 16, 592, 12, C.faint, 2.2);
  T(lp, 'Processed on this iPad', 34, 589, { size: 10.5, weight: 'Medium', color: C.faint, lh: 15 });

  // Middle-right pane: markdown source
  const dp = frame(S, 'Markdown pane', 476, 72, 248, 696, C.slate, 0);
  T(dp, 'MARKDOWN', 16, 9, { size: 9, weight: 'SemiBold', color: C.faintD, lh: 12, ls: 1.0 });
  TR(dp, 'UTF-8', 232, 9, { size: 9, weight: 'Medium', color: C.faintD, lh: 12, ls: 0.6 });
  rect(dp, 0, 28, 248, 1, { fill: C.hairD });
  const src = [
    ['---', C.accentD, 'Medium', 10],
    ['source: Q3-fiscal-report.pdf', C.faintD, 'Regular', 10],
    ['pages: 12', C.faintD, 'Regular', 10],
    ['tokens: ~4280', C.faintD, 'Regular', 10],
    ['---', C.accentD, 'Medium', 10],
    null,
    ['# Q3 Operating Review', C.moon, 'SemiBold', 11.5],
    null,
    ['Revenue grew **18%** QoQ, led by', C.subD, 'Regular', 10],
    ['enterprise renewals and a strong', C.subD, 'Regular', 10],
    ['close in Asia Pacific.', C.subD, 'Regular', 10],
    null,
    ['## Revenue by region', C.moon, 'SemiBold', 10.8],
    null,
    ['| Region | Q2 | Q3 |', C.accentD, 'Medium', 10],
    ['| --- | --- | --- |', C.faintD, 'Regular', 10],
    ['| North America | 12.4M | 14.6M |', C.subD, 'Regular', 10],
    ['| Europe | 8.1M | 9.0M |', C.subD, 'Regular', 10],
    ['| Asia Pacific | 5.3M | 6.8M |', C.subD, 'Regular', 10],
    null,
    ['## Machine-readable summary', C.moon, 'SemiBold', 10.8],
    null,
    ['```json', C.accentD, 'Medium', 10],
    ['{ "region": "NA", "growth": 0.18 }', C.subD, 'Regular', 10],
    ['{ "region": "EU", "growth": 0.11 }', C.subD, 'Regular', 10],
    ['{ "region": "APAC", "growth": 0.28 }', C.subD, 'Regular', 10],
    ['```', C.accentD, 'Medium', 10],
    null,
    ['## Regional notes', C.moon, 'SemiBold', 10.8],
    null,
    ['- Renewals up 22% in North America;', C.subD, 'Regular', 10],
    ['  two new logos signed.', C.subD, 'Regular', 10],
    ['- Europe held steady; margin up 1.4', C.subD, 'Regular', 10],
    ['  points.', C.subD, 'Regular', 10],
    ['- Asia Pacific added two enterprise', C.subD, 'Regular', 10],
    ['  deals.', C.subD, 'Regular', 10]
  ];
  let sy = 42;
  for (const ln of src) {
    if (!ln) { sy += 9; continue; }
    T(dp, ln[0], 14, sy, { size: ln[3], weight: ln[2], color: ln[1], lh: 17, ls: 0.1 });
    sy += 17;
  }
  rect(dp, 0, 666, 248, 1, { fill: C.hairD });
  T(dp, 'Read-only', 16, 676, { size: 9, weight: 'Medium', color: C.faintD, lh: 12, ls: 0.4 });
  TR(dp, 'LF / UTF-8', 232, 676, { size: 9, weight: 'Medium', color: C.faintD, lh: 12, ls: 0.4 });

  // Right column: audit drawer
  const dr = frame(S, 'Audit drawer', 724, 24, 300, 744, C.card, 0);
  rect(S, 724, 24, 1, 744, { fill: C.hair });
  T(dr, 'AI-Readiness Audit', 16, 16, { size: 15, weight: 'SemiBold', color: C.ink, lh: 20 });
  icon(dr, 'shield', 264, 17, 18, C.accent, 2.0);
  T(dr, '6 of 7 checks passed', 16, 44, { size: 12, weight: 'Medium', color: C.sub, lh: 16 });
  for (let i = 0; i < 7; i++) rect(dr, 231 + i * 8, 46, 5, 14, { fill: i === 1 ? C.amber : C.green, r: 2.5 });
  const cw0 = mw('1 safe fix ready', 11.5, 'SemiBold', 0.2) + 10 + 7 + 6 + 12;
  rect(dr, 16, 68, cw0, 26, { fill: C.amberSoft, r: 13 });
  ellipse(dr, 26, 77.5, 7, 7, { fill: C.amber });
  T(dr, '1 safe fix ready', 39, 73, { size: 11.5, weight: 'SemiBold', color: C.amber, lh: 16, ls: 0.2 });

  const pc = frame(dr, 'A2 fix', 16, 106, 268, 248, C.card, 14, {});
  pc.strokes = [solid('#E6D2AC')];
  pc.strokeWeight = 1;
  pc.strokeAlign = 'INSIDE';
  rect(pc, 0, 0, 4, 248, { fill: C.amber });
  rect(pc, 18, 14, 28, 20, { fill: C.sink, r: 5 });
  TC(pc, 'A2', 32, 17, { size: 10, weight: 'SemiBold', color: C.ink, lh: 14 });
  T(pc, 'Table column mismatch', 54, 15, { size: 12.5, weight: 'SemiBold', color: C.ink, lh: 18 });
  const fw2 = mw('Fail', 10.5, 'Medium', 0.2);
  ellipse(pc, 252 - fw2 - 4 - 6, 20.5, 6, 6, { fill: C.amber });
  TR(pc, 'Fail', 252, 16, { size: 10.5, weight: 'Medium', color: C.amber, lh: 15, ls: 0.2 });
  T(pc, 'Separator row has 3 cells; header has 4. Fix pads the missing column.', 18, 42, { size: 11, weight: 'Regular', color: C.sub, lh: 15, w: 234 });
  T(pc, 'BEFORE', 18, 80, { size: 8.5, weight: 'SemiBold', color: C.amber, lh: 12, ls: 0.9 });
  TR(pc, '3 cols', 252, 80, { size: 9.5, weight: 'Medium', color: C.amber, lh: 13, ls: 0.2 });
  rect(pc, 18, 96, 234, 26, { fill: C.amberSoft, r: 6 });
  rect(pc, 18, 96, 3, 26, { fill: C.amber, r: 1.5 });
  T(pc, '| --- | --- | --- |', 28, 101, { size: 10, weight: 'Medium', color: C.ink, lh: 15, ls: 0.3 });
  icon(pc, 'arrow-down', 129, 126, 12, C.amber, 2.0);
  T(pc, 'AFTER', 18, 144, { size: 8.5, weight: 'SemiBold', color: C.green, lh: 12, ls: 0.9 });
  TR(pc, '4 cols', 252, 144, { size: 9.5, weight: 'Medium', color: C.green, lh: 13, ls: 0.2 });
  rect(pc, 18, 160, 234, 26, { fill: C.greenSoft, r: 6 });
  rect(pc, 18, 160, 3, 26, { fill: C.green, r: 1.5 });
  T(pc, '| --- | --- | --- | --- |', 28, 165, { size: 10, weight: 'Medium', color: C.ink, lh: 15, ls: 0.3 });
  rect(pc, 18, 198, 234, 38, { fill: C.accent, r: 10 });
  const bw2 = mw('Apply Safe Fixes', 12.5, 'SemiBold', 0);
  const gw2 = 14 + 6 + bw2 + 6 + 28;
  const gx3 = 18 + (234 - gw2) / 2;
  icon(pc, 'check', gx3, 210, 14, '#FFFFFF', 2.6);
  T(pc, 'Apply Safe Fixes', gx3 + 20, 208, { size: 12.5, weight: 'SemiBold', color: '#FFFFFF', lh: 17 });
  const ppx2 = gx3 + 20 + bw2 + 6;
  rect(pc, ppx2, 209, 28, 16, { fill: '#FFFFFF', r: 5, opacity: 0.2 });
  TC(pc, 'PRO', ppx2 + 14, 211, { size: 8.5, weight: 'Bold', color: '#FFFFFF', lh: 11, ls: 0.7 });

  T(dr, 'OTHER CHECKS', 16, 370, { size: 9, weight: 'SemiBold', color: C.faint, lh: 12, ls: 1.0 });
  TR(dr, 'A1-A7', 284, 370, { size: 9, weight: 'Medium', color: C.faint, lh: 12, ls: 0.5 });
  const dpasses = PASSES;
  dpasses.forEach((p, i) => {
    const ry = 390 + i * 32;
    ellipse(dr, 16, ry + 8, 15, 15, { fill: C.greenSoft });
    icon(dr, 'check', 18.5, ry + 10.5, 10, C.green, 3.0);
    T(dr, p[0], 40, ry + 8, { size: 10, weight: 'SemiBold', color: C.faint, lh: 14, ls: 0.3 });
    T(dr, p[1], 64, ry + 7, { size: 12, weight: 'Medium', color: C.ink, lh: 17 });
    TR(dr, 'Pass', 284, ry + 8, { size: 10.5, weight: 'Medium', color: C.green, lh: 14, ls: 0.2 });
  });

  rect(dr, 16, 654, 268, 40, { fill: C.card, r: 11, stroke: '#C7D3E0', sw: 1.2 });
  const cbw = mw('Copy Fixed Markdown', 12.5, 'SemiBold', 0);
  const cgw = 15 + 8 + cbw;
  const cgx = 16 + (268 - cgw) / 2;
  icon(dr, 'copy', cgx, 666, 15, C.accent, 2.0);
  T(dr, 'Copy Fixed Markdown', cgx + 23, 664, { size: 12.5, weight: 'SemiBold', color: C.accent, lh: 18 });
  TC(dr, 'Fixes run on-device. Nothing is uploaded.', 150, 706, { size: 10, weight: 'Medium', color: C.faint, lh: 14, ls: 0.15 });
}

// ---- build ----
await figma.loadFontAsync({ family: 'Inter', style: 'Regular' });
await figma.loadFontAsync({ family: 'Inter', style: 'Medium' });
await figma.loadFontAsync({ family: 'Inter', style: 'SemiBold' });
await figma.loadFontAsync({ family: 'Inter', style: 'Bold' });

const page = figma.currentPage;
for (const c of [...page.children]) c.remove();
page.name = 'Prototypes';

screen01(page, 0);
screen02(page, 453);
screen03(page, 906);
screen04(page, 1359);
screen05(page, 1812);
screen06(page, 590, 940);

// ---- bounds + overlap audit ----
const issues = [];
function overlaps(a, b) {
  return a.x < b.x + b.width - 1.5 && b.x < a.x + a.width - 1.5 && a.y < b.y + b.height - 1.5 && b.y < a.y + a.height - 1.5;
}
function audit(parent, path, inIcon) {
  const kids = parent.children || [];
  const texts = [];
  for (const c of kids) {
    if (inIcon) continue;
    const isIcon = (c.name || '').indexOf('icon ') === 0;
    if (isIcon) continue;
    if (c.x < -0.6 || c.y < -0.6 || c.x + c.width > parent.width + 0.6 || c.y + c.height > parent.height + 0.6) {
      issues.push(path + ' | ' + c.type + ' "' + (c.name || '') + '" out of bounds: x=' + c.x.toFixed(1) + ' y=' + c.y.toFixed(1) + ' w=' + c.width.toFixed(1) + ' h=' + c.height.toFixed(1) + ' vs parent ' + parent.width + 'x' + parent.height);
    }
    if (c.type === 'TEXT') texts.push(c);
    if (c.children && c.children.length) audit(c, path + '/' + (c.name || c.type), isIcon);
  }
  for (let i = 0; i < texts.length; i++) {
    for (let j = i + 1; j < texts.length; j++) {
      if (overlaps(texts[i], texts[j])) {
        issues.push(path + ' | TEXT overlap: "' + texts[i].name + '" vs "' + texts[j].name + '"');
      }
    }
  }
}
for (const f of page.children) audit(f, f.name, false);

const ids = {};
for (const f of page.children) ids[f.name] = f.id;
JSON.stringify({ ids: ids, audit: issues });
'''

def build_env():
    env = os.environ.copy()
    for k in ("HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "http_proxy", "https_proxy", "all_proxy"):
        env[k] = "http://127.0.0.1:9"
    env["NODE_USE_ENV_PROXY"] = "1"
    return env


def main():
    if not ARCH_FIG.exists():
        sys.exit("missing seed fig: %s" % ARCH_FIG)
    with tempfile.TemporaryDirectory() as td:
        work = Path(td) / "work.fig"
        shutil.copyfile(ARCH_FIG, work)
        p = subprocess.run(
            [OPENPENCIL, "eval", str(work), "--stdin", "-w"],
            input=BUILD_JS.encode("ascii"),
            capture_output=True,
            env=build_env(),
        )
        out = p.stdout.decode("utf-8", "replace")
        err = p.stderr.decode("utf-8", "replace")
        if p.returncode != 0:
            print(out[-2000:])
            print(err[-4000:])
            sys.exit("openpencil eval failed (rc=%d)" % p.returncode)
        payload = None
        for line in reversed(out.splitlines()):
            line = line.strip()
            if not line:
                continue
            try:
                v = json.loads(line)
            except Exception:
                continue
            if isinstance(v, str):
                try:
                    v = json.loads(v)
                except Exception:
                    continue
            if isinstance(v, dict) and "ids" in v:
                payload = v
                break
        if payload is None:
            print(out[-3000:])
            print(err[-4000:])
            sys.exit("could not parse eval output")

        missing = [s for s in SHOTS if s not in payload["ids"]]
        if missing:
            sys.exit("missing frames: %s (have %s)" % (missing, list(payload["ids"])))

        for s in SHOTS:
            target = HERE / (s + ".png")
            r = subprocess.run(
                [OPENPENCIL, "export", str(work), "-f", "png", "-o", str(target), "--node", payload["ids"][s], "-s", "2", "--no-icon-names"],
                capture_output=True,
                env=build_env(),
            )
            if r.returncode != 0:
                print(r.stderr.decode("utf-8", "replace")[-3000:])
                sys.exit("export failed: %s" % s)
            print("wrote %s" % target.name)

        shutil.copyfile(work, OUT_FIG)
        print("wrote %s" % OUT_FIG.name)

        audit = payload.get("audit") or []
        if audit:
            print("AUDIT (%d):" % len(audit))
            for a in audit:
                print("  " + a)
        else:
            print("AUDIT clean")


if __name__ == "__main__":
    main()
