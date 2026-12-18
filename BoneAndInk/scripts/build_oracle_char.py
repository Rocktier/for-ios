#!/usr/bin/env python3
"""Fill `oracleChar` from the 《说文》正体 headword, gated on real Oracular coverage.

The oracle stage renders a codepoint in the bundled 镜原甲骨字库, so the codepoint must
exist in that font or the canvas silently falls back to an SVG sketch. 说文 headword is
the 隶定字 (明→朙, 云→雲 …); where Oracular has no such glyph we keep the modern form
rather than substitute an unrelated character.

Usage: python3 scripts/build_oracle_char.py
"""
import json
from pathlib import Path

from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
GLYPHS = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
ORACULAR = ROOT / "Resources/Oracular.ttf"


def load():
    raw = json.loads(GLYPHS.read_text(encoding="utf-8"))
    return (raw["glyphs"] if isinstance(raw, dict) else raw), raw


def main():
    glyphs, raw = load()
    covered = {chr(c) for c in TTFont(str(ORACULAR)).getBestCmap()}
    changed, uncovered = [], []
    for g in glyphs:
        headword = (g.get("shuowen") or {}).get("headword")
        if not headword or headword == g["hanzi"]:
            continue
        if headword in covered:
            if g.get("oracleChar") != headword:
                g["oracleChar"] = headword
                changed.append((g["hanzi"], headword))
        else:
            uncovered.append((g["hanzi"], headword))

    GLYPHS.write_text(json.dumps(raw, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    text = lambda g: g.get("oracleChar") or g.get("traditional") or g["hanzi"]  # noqa: E731
    missing = [g["hanzi"] for g in glyphs if text(g) not in covered]
    print(f"oracleChar set: {len(changed)} -> {changed}")
    print(f"headword not in Oracular (kept modern form): {uncovered}")
    print(f"oracle render text missing from Oracular: {missing}")


main()
