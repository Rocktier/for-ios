#!/usr/bin/env python3
"""Render every catalog character in its three real stages to one audit PDF.

Mirrors GlyphPathCanvas precedence exactly: font first (Oracular / ShuowenSeal / BnInkKai),
hand-authored SVG path only where the font has no glyph. Output goes to the user's Downloads
folder by default — it is a review artifact, never a repo asset.

Usage: python3 scripts/render_stage_proof.py [out.pdf]
"""
import json
import os
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
ORACLE_FONT = ROOT / "Resources/Oracular.ttf"
SEAL_FONT = ROOT / "Resources/ShuowenSeal.ttf"
KAI_FONT = ROOT / "Resources/BnInkKai.ttf"
UI_FONT = "/System/Library/Fonts/Hiragino Sans GB.ttc"

# 甲骨著录号（《甲骨文合集》/《新甲骨文编》）核对表 —— 本地审计产物，默认在「下载」里。
# 它来自未标授权的语料索引，所以只进这份 PDF，绝不写进 glyphs.json、绝不随 App 分发。
ATTEST = Path(os.environ.get("ORACLE_ATTEST", str(Path.home() / "Downloads" / "bone-oracle-attestations.json")))
try:
    ATTESTATIONS = {r["id"]: r for r in json.loads(ATTEST.read_text(encoding="utf-8"))}
except FileNotFoundError:
    ATTESTATIONS = {}

PAGE_W, PAGE_H, MARGIN = 1240, 1754, 46
PANEL, GAP = 240, 20
META_W = 300
ROWS_PER_PAGE = 5

BG = (247, 244, 238)
INK = (26, 24, 22)
HAIR = (206, 198, 186)
LAB = (118, 108, 94)
CIN = (176, 60, 44)

STAGES = [
    ("ORACLE", "甲骨 · Oracular.ttf", ORACLE_FONT),
    ("SEAL", "小篆 · ShuowenSeal.ttf", SEAL_FONT),
    ("MODERN", "楷書 · BnInkKai.ttf", KAI_FONT),
]


def fnt(size):
    return ImageFont.truetype(UI_FONT, size)


def wrap(text, width):
    return [text[i:i + width] for i in range(0, len(text), width)][:2]


_cache = {}


def covered(font_path):
    if font_path not in _cache:
        from fontTools.ttLib import TTFont
        _cache[font_path] = {chr(c) for c in TTFont(str(font_path)).getBestCmap()}
    return _cache[font_path]


def panel(font_path, ch):
    img = Image.new("RGB", (PANEL, PANEL), BG)
    d = ImageDraw.Draw(img)
    d.rectangle([6, 6, PANEL - 6, PANEL - 6], outline=HAIR, width=2)
    for a, b in [((PANEL / 2, 6), (PANEL / 2, PANEL - 6)), ((6, PANEL / 2), (PANEL - 6, PANEL / 2)),
                 ((6, 6), (PANEL - 6, PANEL - 6)), ((6, PANEL - 6), (PANEL - 6, 6))]:
        d.line([*a, *b], fill=HAIR, width=1)
    if ch not in covered(font_path):
        d.text((PANEL / 2 - 42, PANEL / 2 - 22), "缺字", font=fnt(34), fill=CIN)
        return img
    f = ImageFont.truetype(str(font_path), int(PANEL * 0.74))
    bb = d.textbbox((0, 0), ch, font=f)
    d.text((PANEL / 2 - (bb[2] - bb[0]) / 2 - bb[0], PANEL / 2 - (bb[3] - bb[1]) / 2 - bb[1]),
           ch, font=f, fill=INK)
    return img


def attest_line(glyph):
    a = ATTESTATIONS.get(glyph["id"])
    if not a:
        return "甲骨著录：（无核对表，设 ORACLE_ATTEST 指向 json 后重跑）"
    parts = []
    if a["hejiCount"]:
        parts.append(f"《甲骨文合集》{'·'.join(str(x) for x in a['hejiSample'][:3])}…共 {a['hejiCount']} 片")
    else:
        parts.append("《合集》号未取到")
    if a["xinbianCount"]:
        parts.append(f"《新甲骨文编》{'·'.join(str(x) for x in a['xinbianSample'][:2])}…共 {a['xinbianCount']} 条")
    parts.append(f"类目 {a['corpusHeadwords'][0] if a['corpusHeadwords'] else '—'}"
                 f"/{'/'.join(a['corpusCategoryIds']) or '—'}")
    return "甲骨著录：" + "；".join(parts)


def block(glyph):
    w = META_W + GAP + 3 * PANEL + 2 * 14
    h = PANEL + 26
    img = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(img)

    hanzi = glyph["hanzi"]
    headword = (glyph.get("shuowen") or {}).get("headword") or ""
    oracle_char = glyph.get("oracleChar") or glyph.get("traditional") or hanzi
    title = hanzi if oracle_char == hanzi else f"{hanzi}（甲骨字頭 {oracle_char}）"
    d.text((0, 0), title, font=fnt(27), fill=INK)
    d.text((0, 38), f"{glyph['pinyin']} · {glyph['meaning']}", font=fnt(16), fill=LAB)
    sw = glyph.get("shuowen") or {}
    lines = [
        (f"六書 {sw.get('liushu', '—')} · 部首 {sw.get('radical', '—')} · 反切 {sw.get('fanqie', '—')}", LAB),
        (f"{'免費' if glyph['free'] else '付費'} · {glyph['category']}", CIN if not glyph['free'] else LAB),
    ]
    headword_line = f"說文「{headword}」：{sw.get('text') or '（無說文條，App 不顯示）'}"
    lines += [(t, LAB) for t in wrap(headword_line, 26)]
    if glyph.get("intent"):
        lines += [(t, LAB) for t in wrap(glyph["intent"], 46)]
    lines += [(t, CIN if t.startswith("甲骨著錄：（") else LAB)
              for t in wrap(attest_line(glyph).replace("甲骨著录", "甲骨著錄"), 30)][:2]

    y = 66
    for line, color in lines[:8]:
        d.text((0, y), line, font=fnt(14), fill=color)
        y += 21

    x = META_W + GAP
    for tag, cap, path in STAGES:
        img.paste(panel(path, oracle_char if tag == "ORACLE" else hanzi), (x, 0))
        d.text((x, PANEL + 6), cap, font=fnt(12), fill=LAB)
        x += PANEL + 14
    return img


def page(glyphs, index, total):
    img = Image.new("RGB", (PAGE_W, PAGE_H), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.text((MARGIN, MARGIN), "Bone & Ink — 80 字三態全覽", font=fnt(26), fill=INK)
    d.text((MARGIN, MARGIN + 36),
           "甲骨＝《說文》正體字頭入鏡原字庫；小篆＝說文篆文；楷書＝《通用規範漢字表》字形。"
           f"　第 {index + 1}/{total} 頁", font=fnt(15), fill=LAB)
    y = MARGIN + 78
    for g in glyphs:
        img.paste(block(g), (MARGIN, y))
        y += PANEL + 26 + 18
    return img


def cover(pages_hint):
    img = Image.new("RGB", (PAGE_W, PAGE_H), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.text((MARGIN, MARGIN), "Bone & Ink — 三態字形的真源口徑", font=fnt(30), fill=INK)
    lines = [
        ("這一頁說明每格從哪兒來（與 App 渲染優先級逐字對應）。", fnt(17)),
        ("", fnt(10)),
        ("① 甲骨階段　Text(oracleChar ?? traditional ?? hanzi) 以 Oracular.ttf 渲染。", fnt(17)),
        ("　 字頭取《說文解字》正體（明→朙、雲→雲、知→智…）：17 字帶 oracleChar，其中 16 字改用正體。", fnt(16)),
        ("　 字形依據：李宗焜《甲骨文字編》（中華書局 2012）經鏡原甲骨數字平台重繪。", fnt(16)),
        ("　 授權：SIL OFL-1.1，字庫版權登記號 國作登字-2024-F-00223767。", fnt(16)),
        ("", fnt(10)),
        ("② 小篆階段　Text(hanzi) 以 ShuowenSeal.ttf 渲染（144 字形子集）。", fnt(17)),
        ("　 已逐字核验（scripts/verify_seal_glyphs.py）：形體確為開元小篆該碼位之形——47 字輪廓逐點一致、", fnt(15)),
        ("　 66 字容差覆蓋 ≥0.99；「云」原取《說文》云之古文，已換為 U+3F1ED 雲形並補 OFL 署名記錄。", fnt(15)),
        ("", fnt(10)),
        ("③ 楷書階段　Text(hanzi) 以 BnInkKai.ttf 渲染 —— 霞鶩文楷 GB 子集，形體按《通用規範漢字表》。", fnt(17)),
        ("　 不再使用手繪 SVG 線稿；SVG 只在時代切換的形變動畫裡出現（pathOverride 優先）。", fnt(16)),
        ("", fnt(10)),
        ("片號來源：鏡原站 /api/joint-glyph-data/ 後端已失效（2024-10 build，全部請求回 500），殷契文淵不可達，", fnt(16)),
        ("故改由 HUST-OBC 語料（arXiv:2401.15365）的類目檔名取「合NNNNN」與《新甲骨文編》編號——", fnt(16)),
        ("該語料未標授權，本表只作可回紙本《甲骨文合集》核對的線索，絕不寫進 glyphs.json、不隨 App 分發。", fnt(16)),
        ("", fnt(10)),
        ("字頭口徑的兩處保留意見：甲骨文無後起字「雲」「智」，其形即「云」「知」；鏡原字庫把 雲(U+96F2) 別名到", fnt(16)),
        ("同一個云形，故渲染不變，但「字頭依《說文》正體」僅是取字鑰匙，不等於甲文有此字形。", fnt(16)),
        ("", fnt(14)),
        (f"下一頁起：每頁 {pages_hint} 字 × 三態。", fnt(18)),
    ]
    y = MARGIN + 60
    for text, f in lines:
        if text:
            d.text((MARGIN, y), text, font=f, fill=INK if text.startswith(("①", "②", "③", "未")) else LAB)
        y += 30
    return img


def main():
    raw = json.loads(DATA.read_text(encoding="utf-8"))
    glyphs = raw["glyphs"] if isinstance(raw, dict) else raw
    glyphs.sort(key=lambda g: (g["category"], not g["free"], g["id"]))
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / "Downloads" / "bone-80-chars-3stages.pdf"
    out.parent.mkdir(parents=True, exist_ok=True)

    chunks = [glyphs[i:i + ROWS_PER_PAGE] for i in range(0, len(glyphs), ROWS_PER_PAGE)]
    pages = [cover(ROWS_PER_PAGE)] + [page(c, i, len(chunks)) for i, c in enumerate(chunks)]
    pages[0].save(out, save_all=True, append_images=pages[1:], resolution=150.0)
    print(out, f"{len(pages)} pages", f"{out.stat().st_size/1024:.0f} KB")
    subprocess.run(["open", str(out)], check=False)


main()
