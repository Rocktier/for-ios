#!/usr/bin/env python3
"""给 Resources/ShuowenSeal.ttf 补 OFL 署名记录，并把「云」的小篆换成 雲 形。

为什么动这一个字：App 的說文条目引「雲，山川气也」（见 glyphs.json 的 shuowen.headword=雲），
而原切片在 U+4E91 码位上放的是《說文》「云」的古文形（无雨头），字头与字形对不上。
替换形取開元小篆 U+3F1ED（kSEAL_MCJK=雲，形体重描自陳昌治本《說文解字》公版扫描）。

参考形来自 https://github.com/frankslin/kaiyuan-small-seal-font （SIL OFL-1.1）；
码位映射链：Unicode 18 kSEAL_MCJK（SealSources.txt）+ OpenCC SealCharacters/SealVariants（Apache-2.0）。
坐标换算：開元 SVG viewBox 为 0 -880 1000 1000（y 向下），本字体 upem 1000 / ascent 880 / descent -120，
故 font_y = -svg_y，其余一比一。

Usage: python3 scripts/patch_seal_glyphs.py [svg_dir]     # 默认 /tmp/ky/svg
"""
import sys
from pathlib import Path

from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
FONT = ROOT / "Resources/ShuowenSeal.ttf"
SVG_DIR = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/ky/svg")

REPLACEMENTS = {"云": "3F1ED"}

NAME = {
    0: "Copyright (c) 2026 Kaiyuan Small Seal Font Contributors. Subset by Bone & Ink.",
    13: "Based on 開元小篆 https://github.com/frankslin/kaiyuan-small-seal-font (SIL OFL-1.1), "
        "whose forms are re-traced from the public-domain 陳昌治本《說文解字》scans. "
        "Codepoint mapping via Unicode 18.0 kSEAL_MCJK (SealSources.txt, Unicode-3.0) and "
        "OpenCC SealCharacters/SealVariants (Apache-2.0). Reproduce: scripts/patch_seal_glyphs.py",
    14: "SIL Open Font License, Version 1.1",
    11: "https://github.com/frankslin/kaiyuan-small-seal-font",
}


def contours_of(cp):
    p = SVG_DIR / f"u{cp}.svg"
    if not p.exists():
        raise SystemExit(f"缺少参考形 {p}；先取回開元小篆 glyphs/u{cp}.svg 再跑")
    d = "".join(part for part in _path_attrs(p))
    rec = RecordingPen()
    parse_path(d, rec)
    pen = TTGlyphPen(None)
    flipped = TransformPen(pen, (1, 0, 0, -1, 0, 0))
    rec.replay(Cu2QuPen(flipped, max_err=1.0, reverse_direction=True))
    return pen.glyph(), len(d)


def _path_attrs(p):
    import re
    return re.findall(r'\bd="([^"]+)"', p.read_text(encoding="utf-8"))


def main():
    font = TTFont(str(FONT))
    cmap = font.getBestCmap()
    for ch, cp in REPLACEMENTS.items():
        name = cmap.get(ord(ch))
        if not name:
            raise SystemExit(f"字体里没有 {ch}")
        glyph, n = contours_of(cp)
        old = font["glyf"][name]
        font["glyf"][name] = glyph
        print(f"{ch} (U+{ord(ch):04X}) ← 開元 U+{cp}: 轮廓 {old.numberOfContours} → {glyph.numberOfContours} 条，"
              f"路径 {n} 字符")
    for nid, value in NAME.items():
        font["name"].setName(value, nid, 3, 1, 0x409)
    font["head"].flags |= 0b11
    font.save(str(FONT))
    print(f"{FONT.name}: {FONT.stat().st_size/1024:.1f} KB，署名记录已补 (nameID 0/11/13/14)")


main()
