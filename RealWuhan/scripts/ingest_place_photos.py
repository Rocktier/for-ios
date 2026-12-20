#!/usr/bin/env python3
"""Ingest locally-held place photographs as `web`-kind credits.

`fetch_place_photos.py` can only ship what Wikimedia licences freely, and for these
places no free file shows the subject at all. The photographs here were collected
from public websites, so they are recorded as kind "web" with the provenance that
was actually observed in each file (EXIF camera, watermark, or neither) and the
About page labels them instead of claiming a free licence.

    python3 scripts/ingest_place_photos.py --src /tmp/rwphotos [--dry-run]
"""
import argparse
import json
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fetch_place_photos as fp  # noqa: E402  (shares the imageset writer + manifest)

WEB_AUTHOR = "Web source (photographer unidentified)"
WEB_LICENSE = "Copyright stays with the photographer"

# place_id -> (source filename, trim fraction per edge, provenance as observed)
ENTRIES = {
    "place-hanzheng-street": ("汉正街.jpeg", 0.0,
                              "No camera EXIF in the file; saved from a website."),
    "place-liangdao-street": ("粮道街.jpeg", 0.0,
                              "No camera EXIF in the file; saved from a website."),
    "place-eagle-altar": ("新华路水产市场.png", 0.0,
                          "Re-encoded PNG with no EXIF; saved from a website."),
    "place-zhang-zhidong-museum": ("张之洞与武汉博物馆.jpeg", 0.0,
                                   "No camera EXIF in the file; saved from a website."),
    "place-he-art-museum": ("合美术馆.jpeg", 0.0,
                            "No camera EXIF in the file; saved from a website."),
    "place-vox-livehouse": ("VOX Livehouse.jpeg", 0.0,
                            "Camera EXIF: Apple iPhone 8, iOS 13.1.2, shot 2019-10-20."),
    "place-east-lake-plum-garden": ("东湖梅园.jpg", 0.0,
                                    "EXIF stripped to 4 tags; saved from a website."),
    "place-guanggu-times-square-night-market": ("光谷时代广场夜市.jpg", 0.0,
                                                "大众点评 user upload (EXIF: Xiaomi Redmi Note 7 Pro, "
                                                "2024-01-12); platform watermark cropped out."),
    "place-wuhan-marco-polo-hotel": ("武汉马哥孛罗酒店.jpeg", 0.06,
                                     "No camera EXIF; social-app frame border cropped away."),
}


def to_square(path: Path, trim: float) -> Image.Image:
    im = Image.open(path).convert("RGB")
    if trim:
        w, h = im.size
        dx, dy = int(w * trim), int(h * trim)
        im = im.crop((dx, dy, w - dx, h - dy))
    w, h = im.size
    side = min(w, h)
    left, top = (w - side) // 2, (h - side) // 2
    return im.crop((left, top, left + side, top + side)).resize((600, 600), Image.LANCZOS)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", required=True, help="directory holding the source photographs")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    src = Path(args.src).expanduser()
    places = json.loads(fp.PLACES.read_text(encoding="utf-8"))["items"]
    names = {p["id"]: (p.get("nameZh") or p["name"]) for p in places}
    en_names = {p["id"]: p["name"] for p in places}

    existing = {}
    if fp.CREDITS.exists():
        existing = {row["place_id"]: row for row in json.loads(fp.CREDITS.read_text(encoding="utf-8"))}

    rows = dict(existing)
    for pid, (filename, trim, note) in ENTRIES.items():
        path = src / filename
        if not path.exists():
            print(f"MISS   {pid}  ({path})")
            return 1
        slug = pid.removeprefix("place-")
        if pid in existing and existing[pid].get("kind") != "web":
            print(f"BLOCK  {pid} already carries a Commons row — refusing to overwrite it")
            return 1
        if args.dry_run:
            print(f"dry    {pid}  {names.get(pid)}  <- {filename} (trim {trim})")
            continue

        work = Path(f"/tmp/rw-ingest-{slug}.jpg")
        to_square(path, trim).save(work, quality=95)
        asset_file = fp.write_imageset(slug, work)
        work.unlink()
        heic = fp.ASSETS / f"rw-place-{slug}.imageset" / asset_file
        rows[pid] = {
            "file_title": filename,
            "file_page": "",
            "thumb_url": "",
            "width": 600,
            "height": 600,
            "author": WEB_AUTHOR,
            "license": WEB_LICENSE,
            "matched_query": "local-ingest",
            "kind": "web",
            "note": note,
            "place_id": pid,
            "place_name": en_names.get(pid, ""),
            "asset": f"rw-place-{slug}",
            "asset_file": asset_file,
            "bytes": heic.stat().st_size,
        }
        print(f"ingest {pid}  {names.get(pid)}  -> rw-place-{slug}.{asset_file.split('.')[-1]} "
              f"({heic.stat().st_size // 1024} KB)")

    if args.dry_run:
        return 0

    ordered = sorted(rows.values(), key=lambda r: r["place_id"])
    fp.CREDITS.parent.mkdir(parents=True, exist_ok=True)
    fp.CREDITS.write_text(json.dumps(ordered, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    fp.write_swift_credits(ordered)
    web = [r for r in ordered if r.get("kind") == "web"]
    print(f"\nmanifest {len(ordered)} rows ({len(web)} web, {len(ordered) - len(web)} commons)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
