#!/usr/bin/env python3
"""Subset 霞鹜文楷 GB → Resources/BnInkKai.ttf (the Modern stage's 楷书 face).

上游：github.com/lxgw/LxgwWenkaiGB（release 资产 LXGWWenKaiGB-Regular.ttf），SIL OFL-1.1。
选它而非系统黑体：其 GB 分支按《通用规范汉字表》(2013) 定形，正是现代态要的规范楷书形。
子集改名 BnInkKai：上游 RFN 是「霞鹜/霞鶩/落霞孤鹜/落霞孤鶩/LXGW」，其附加许可只允许
「仅作 web 字体且不可安装为桌面字体」的子集沿用 RFN，App 随包字体不属此列，故必须改名。

Usage: python3 scripts/build_kai_subset.py /path/to/LXGWWenKaiGB-Regular.ttf
"""
import json
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
GLYPHS = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
OUT = ROOT / "Resources/BnInkKai.ttf"
UPSTREAM = "https://github.com/lxgw/LxgwWenkaiGB"

SOURCE = sys.argv[1] if len(sys.argv) > 1 else "/tmp/LXGWWenKaiGB-Regular.ttf"

NAME = {
    0: "Copyright © 2022-2026 LXGW (https://github.com/lxgw/LxgwWenkaiGB), "
       "with Reserved Font Name 霞鹜, 霞鶩, 落霞孤鹜, 落霞孤鶩 and LXGW. Subset: Bone & Ink.",
    1: "BnInkKai",
    2: "Regular",
    3: "BnInkKai:Subset-1.0",
    4: "BnInkKai — subset of LXGW WenKai GB (楷书, 《通用规范汉字表》 shapes)",
    6: "BnInkKai-Regular",
    13: "Bone & Ink subsets this OFL-1.1 font to the 80 catalog characters. "
        f"Full source and license: {UPSTREAM}",
    14: "SIL Open Font License, Version 1.1",
    16: "BnInkKai",
    17: "BnInkKai-Regular",
}


def new_name_table():
    from fontTools.ttLib.tables._n_a_m_e import table__n_a_m_e
    return table__n_a_m_e()


def main():
    raw = json.loads(GLYPHS.read_text(encoding="utf-8"))
    glyphs = raw["glyphs"] if isinstance(raw, dict) else raw
    text = "".join(sorted({g["hanzi"] for g in glyphs}))

    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.hinting = False
    opts.desubroutinize = True
    opts.name_IDs = ["*"]
    opts.notdef_outline = True

    font = TTFont(SOURCE)
    before = len({chr(c) for c in font.getBestCmap()})
    subsetter = subset.Subsetter(options=opts)
    subsetter.populate(text=text)
    subsetter.subset(font)

    have = {chr(c) for c in font.getBestCmap()}
    missing = [c for c in text if c not in have]
    if missing:
        raise SystemExit(f"upstream font lacks {missing}; refusing to write a partial face")

    font["name"] = new_name_table()
    for name_id, value in NAME.items():
        font["name"].setName(value, name_id, 3, 1, 0x0409)

    font.save(str(OUT))
    print(f"{OUT.name}: {before} -> {len(have)} codepoints, "
          f"{len(text)} catalog characters kept, {OUT.stat().st_size/1024:.1f} KB")


main()
