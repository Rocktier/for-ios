#!/usr/bin/env python3
"""Turn generated artwork PNGs into shipped assets: HEIC imageset + glyphs.json link.

Same pipeline used for the first 15 images: SceneMint returns 1024x1536 PNG
(~3 MB); HEIC at quality 70 lands at ~240 KB, which is what keeps 80 illustrations
inside a download-friendly bundle. Idempotent — an imageset that already holds a
heic is skipped unless --force.

Usage: python3 scripts/import_artwork.py [--src artwork] [--ids lin,sen] [--force] [--dry-run]
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLYPHS = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
ASSETS = ROOT / "Sources/BoneAndInkApp/Assets.xcassets/Artwork"

def contents_json(glyph_id: str) -> str:
    return json.dumps({
        "images": [{
            "filename": f"artwork-{glyph_id}.heic",
            "idiom": "universal",
            "scale": "1x",
        }],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n"


def to_heic(png: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(".tmp.heic")
    subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "70",
                    str(png), "--out", str(tmp)], check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    tmp.replace(dest)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=str(ROOT / "artwork"))
    ap.add_argument("--ids", default="", help="comma-separated glyph ids (default: every png in --src)")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    src = Path(args.src)
    wanted = {s.strip() for s in args.ids.split(",") if s.strip()}
    pngs = sorted(src.glob("artwork-*.png"))
    if not pngs:
        sys.exit(f"no artwork-*.png under {src} — run scripts/generate_artwork.py first")

    raw = json.loads(GLYPHS.read_text(encoding="utf-8"))
    by_image = {f"artwork-{g['id']}": g for g in raw}

    linked, skipped = [], []
    for png in pngs:
        glyph_id = png.stem.removeprefix("artwork-")
        if wanted and glyph_id not in wanted:
            continue
        name = png.stem
        glyph = by_image.get(name)
        if glyph is None:
            print(f"!! {name}: no glyph with this id — skipping", file=sys.stderr)
            skipped.append(glyph_id)
            continue
        if png.stat().st_size < 20_000:
            print(f"!! {name}: png only {png.stat().st_size} B — regenerate", file=sys.stderr)
            skipped.append(glyph_id)
            continue
        imageset = ASSETS / f"{name}.imageset"
        heic = imageset / f"{name}.heic"
        if args.dry_run:
            print(f"would import {name} <- {png.name}")
            continue
        if heic.exists() and not args.force:
            print("skip existing", heic.name)
        else:
            to_heic(png, heic)
            (imageset / "Contents.json").write_text(contents_json(glyph_id), encoding="utf-8")
        glyph["artwork"]["imageName"] = name
        linked.append(glyph_id)

    if args.dry_run:
        print(f"--dry-run: {len(pngs)} pngs seen")
        return 0

    GLYPHS.write_text(json.dumps(raw, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"linked {len(linked)}: {' '.join(linked)}")
    if skipped:
        print(f"skipped {len(skipped)}: {' '.join(skipped)}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
