#!/usr/bin/env python3
"""Fill data/artwork-prompts.json from glyphs.json so every character has a job.

The 15 already-run entries stay byte-identical (they produced the shipped art).
New concepts come from each glyph's artwork.visualConcept, with the bare
Chinese character removed: the style template forbids readable glyphs in the
image, and naming one invites the model to draw it.

Usage: python3 scripts/build_artwork_manifest.py [--dry-run]
"""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLYPHS = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
MANIFEST = ROOT / "data/artwork-prompts.json"

CJK = re.compile(r"[㐀-䶿一-鿿豈-﫿]")
CLAUSE = re.compile(r"[,.]| — ")
# Concepts whose every clause names the character: keep a hand-written image brief.
OVERRIDES = {
    "lin": "Two tall trees standing close together, moonlight between their trunks.",
    "sen": "A deep layered forest, one tall tree above two below, fading into mist.",
}


def derive(glyph_id: str, concept: str) -> str:
    if glyph_id in OVERRIDES:
        return OVERRIDES[glyph_id]
    kept = [s.strip(" .") for s in CLAUSE.split(concept) if s.strip(" .") and not CJK.search(s)]
    if not kept:
        raise SystemExit(f"{glyph_id}: every clause names the character — put a concept in OVERRIDES\n  {concept}")
    out = ", ".join(kept)
    return out[0].upper() + out[1:] + "."


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    raw = json.loads(GLYPHS.read_text(encoding="utf-8"))
    glyphs = raw["glyphs"] if isinstance(raw, dict) else raw
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    known = {m["id"] for m in manifest}
    free_by_id = {g["id"]: g["free"] for g in glyphs}
    for job in manifest:
        job["tier"] = "free" if free_by_id.get(job["id"]) else "paid"

    added = []
    for g in glyphs:
        if g["id"] in known:
            continue
        concept = derive(g["id"], g["artwork"]["visualConcept"])
        if not concept:
            raise SystemExit(f"{g['id']}: concept emptied by the CJK strip — author it by hand")
        added.append({"id": g["id"], "hanzi": g["hanzi"], "tier": "free" if g["free"] else "paid",
                      "concept": concept})

    for job in added:
        print(f"{job['id']:10} {job['tier']:4} {job['concept']}")

    if args.dry_run:
        print(f"--dry-run: {len(manifest)} kept, {len(added)} would be added")
        return 0

    jobs = manifest + added
    MANIFEST.write_text(json.dumps(jobs, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{MANIFEST}: {len(jobs)} jobs ({len(added)} new)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
