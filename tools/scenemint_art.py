#!/usr/bin/env python3
"""Generate and bundle AI pack art for any app in this repo (SceneMint Pro backend).

  gen     POST /api/auth/login -> /api/images/generations -> poll -> download PNG
  import  sips PNG -> HEIC q70 into an .imageset with a universal 1x Contents.json

Manifest shape (JSON):
  {"style": "...{concept}...", "ratio": "2:3",
   "items": [{"id": "cat-tech", "concept": "...", "ratio": "1:1"}]}

An item's own "ratio" wins over the manifest-level one.

Credentials from SCENEMINT_EMAIL / SCENEMINT_PASSWORD only; never written to disk.
Existing PNGs larger than 10 KB are skipped, so re-runs only fill gaps.

  SCENEMINT_EMAIL=... SCENEMINT_PASSWORD=... python3 tools/scenemint_art.py gen \
      --manifest Longown/data/pack-art.json --out /tmp/longown-art
  python3 tools/scenemint_art.py import --manifest Longown/data/pack-art.json \
      --src /tmp/longown-art --assets Longown/Longown/Assets.xcassets/PackArt
"""
from __future__ import annotations

import argparse
import http.cookiejar
import json
import os
import subprocess
import sys
import time
import urllib.request
import uuid
from pathlib import Path

BASE = "https://images.sunls.de"
NO_TEXT = ("No text, no letters, no digits, no readable or invented characters, no logo, "
           "no watermark, no border, no frame.")


class Client:
    def __init__(self, email: str, password: str):
        self.jar = http.cookiejar.CookieJar()
        self.op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(self.jar))
        self.op.addheaders = [
            ("User-Agent", "Mozilla/5.0"), ("Accept", "application/json"),
            ("Referer", BASE + "/app/"), ("Origin", BASE),
        ]
        self.json("POST", "/api/auth/login", {"email": email, "password": password})

    def json(self, method: str, path: str, payload=None):
        data = json.dumps(payload).encode() if payload is not None else None
        req = urllib.request.Request(BASE + path, data=data, method=method,
                                     headers={"Content-Type": "application/json"})
        with self.op.open(req, timeout=90) as resp:
            raw = resp.read().decode()
        body = json.loads(raw) if raw else {}
        if body.get("code", 0) not in (0, None):
            raise RuntimeError(f"{method} {path}: {body.get('message')}")
        return body

    def download(self, url: str, dest: Path) -> None:
        req = urllib.request.Request(url) if url.startswith("http") else urllib.request.Request(BASE + url)
        with self.op.open(req, timeout=180) as resp, open(dest, "wb") as out:
            while chunk := resp.read(1 << 16):
                out.write(chunk)

    def generate(self, prompt: str, ratio: str, count: int = 1):
        res = self.json("POST", "/api/images/generations",
                        {"id": str(uuid.uuid4()), "prompt": prompt, "aspectRatio": ratio, "count": count})
        return res["data"]["items"]

    def wait(self, item_id: str, timeout: int = 300) -> dict:
        deadline = time.time() + timeout
        while time.time() < deadline:
            item = self.json("GET", f"/api/images/generations/{item_id}")["data"]
            if item.get("status") == "succeeded":
                return item
            if item.get("status") in ("failed", "error", "cancelled"):
                raise RuntimeError(f"generation {item_id} failed: {item}")
            time.sleep(4)
        raise TimeoutError(f"generation {item_id} timed out")


def load_manifest(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    if "{concept}" not in data.get("style", ""):
        sys.exit(f"{path}: style must contain the {{concept}} placeholder")
    return data


def pick(manifest: dict, ids: str) -> list[dict]:
    wanted = {s.strip() for s in ids.split(",") if s.strip()}
    items = [i for i in manifest["items"] if not wanted or i["id"] in wanted]
    if wanted and len(items) != len(wanted):
        missing = wanted - {i["id"] for i in items}
        sys.exit(f"manifest has no such ids: {' '.join(sorted(missing))}")
    return items


def cmd_gen(args) -> int:
    email = os.environ.get("SCENEMINT_EMAIL")
    password = os.environ.get("SCENEMINT_PASSWORD")
    if not email or not password:
        sys.exit("set SCENEMINT_EMAIL and SCENEMINT_PASSWORD")
    manifest = load_manifest(Path(args.manifest))
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    client = Client(email, password)
    ratio = args.ratio or manifest.get("ratio", "2:3")
    for job in pick(manifest, args.ids):
        dest = out / f"{args.prefix}-{job['id']}.png"
        if dest.exists() and dest.stat().st_size > 10_000:
            print("skip", dest.name)
            continue
        item = client.generate(manifest["style"].format(concept=job["concept"]) + " " + NO_TEXT,
                               job.get("ratio", ratio))[0]
        print("queued", job["id"], item["id"], flush=True)
        done = client.wait(item["id"])
        client.download(done["images"][0]["url"], dest)
        print("saved", dest, dest.stat().st_size, flush=True)
    return 0


def cmd_import(args) -> int:
    src = Path(args.src)
    assets = Path(args.assets)
    manifest = load_manifest(Path(args.manifest))
    pngs = sorted(src.glob(f"{args.prefix}-*.png"))
    if not pngs:
        sys.exit(f"no {args.prefix}-*.png under {src} — run gen first")
    known = {i["id"] for i in manifest["items"]}
    for png in pngs:
        key = png.stem.removeprefix(f"{args.prefix}-")
        if key not in known:
            print(f"!! {png.name}: not in manifest — skipping", file=sys.stderr)
            continue
        if png.stat().st_size < 20_000:
            print(f"!! {png.name}: only {png.stat().st_size} B — regenerate", file=sys.stderr)
            continue
        imageset = assets / f"{png.stem}.imageset"
        heic = imageset / f"{png.stem}.heic"
        if heic.exists() and not args.force:
            print("skip existing", heic.name)
            continue
        imageset.mkdir(parents=True, exist_ok=True)
        tmp = imageset / "tmp.heic"
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "70",
                        str(png), "--out", str(tmp)], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        tmp.replace(heic)
        (imageset / "Contents.json").write_text(json.dumps({
            "images": [{"filename": heic.name, "idiom": "universal", "scale": "1x"}],
            "info": {"author": "xcode", "version": 1},
        }, indent=2) + "\n", encoding="utf-8")
        print("imported", png.stem)
    return 0


def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("gen")
    g.add_argument("--manifest", required=True)
    g.add_argument("--out", required=True)
    g.add_argument("--prefix", required=True)
    g.add_argument("--ids", default="")
    g.add_argument("--ratio", default="", help="override manifest ratio")
    g.set_defaults(func=cmd_gen)
    i = sub.add_parser("import")
    i.add_argument("--manifest", required=True)
    i.add_argument("--src", required=True)
    i.add_argument("--assets", required=True)
    i.add_argument("--prefix", required=True)
    i.add_argument("--force", action="store_true")
    i.set_defaults(func=cmd_import)
    args = ap.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
