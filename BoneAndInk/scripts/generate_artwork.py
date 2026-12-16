#!/usr/bin/env python3
"""Web-independent SceneMint Pro client for Bone & Ink artwork.

Workflow (extracted from images.sunls.de/app):
  POST /api/auth/login {email,password} -> cookie session
  POST /api/images/generations {id,prompt,aspectRatio,count} -> item id
  GET  /api/images/generations/{itemId} -> poll until succeeded -> images[0].url
  GET  {url} -> PNG

Credentials come from env SCENEMINT_EMAIL / SCENEMINT_PASSWORD (never stored).
Existing artwork-<id>.png files are skipped, so re-runs only fill gaps.

Usage:
  SCENEMINT_EMAIL=... SCENEMINT_PASSWORD=... python3 scripts/generate_artwork.py --ids ri,shui
  python3 scripts/generate_artwork.py --tier free --out /tmp/bone-art
"""
from __future__ import annotations

import argparse
import http.cookiejar
import json
import os
import sys
import time
import urllib.request
import uuid
from pathlib import Path

BASE = "https://images.sunls.de"
ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "data/artwork-prompts.json"
STYLE = ("Minimalist Song-dynasty East Asian ink illustration on warm rice paper, vertical 2:3. "
         "{concept}. Muted sumi ink, one restrained cinnabar accent, vast empty paper, "
         "calm museum-quality editorial composition. No text, no letters, no readable Chinese characters, "
         "no watermark, no border, no people.")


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
        req = urllib.request.Request(BASE + path, data=data, method=method, headers={"Content-Type": "application/json"})
        with self.op.open(req, timeout=90) as resp:
            raw = resp.read().decode()
        body = json.loads(raw) if raw else {}
        if body.get("code", 0) not in (0, None):
            raise RuntimeError(f"{method} {path}: {body.get('message')}")
        return body

    def download(self, path: str, dest: Path) -> None:
        req = urllib.request.Request(BASE + path)
        with self.op.open(req, timeout=180) as resp, open(dest, "wb") as out:
            while chunk := resp.read(1 << 16):
                out.write(chunk)

    def generate(self, prompt: str, ratio: str = "2:3", count: int = 1):
        request_id = str(uuid.uuid4())
        res = self.json("POST", "/api/images/generations",
                        {"id": request_id, "prompt": prompt, "aspectRatio": ratio, "count": count})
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


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ids", default="", help="comma-separated glyph ids")
    ap.add_argument("--tier", choices=["free", "paid", "all"], default="all")
    ap.add_argument("--out", default=str(ROOT / "artwork"))
    ap.add_argument("--ratio", default="2:3")
    args = ap.parse_args()
    email = os.environ.get("SCENEMINT_EMAIL")
    password = os.environ.get("SCENEMINT_PASSWORD")
    if not email or not password:
        sys.exit("set SCENEMINT_EMAIL and SCENEMINT_PASSWORD")
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    wanted = {s.strip() for s in args.ids.split(",") if s.strip()}
    jobs = [m for m in manifest
            if (not wanted or m["id"] in wanted)
            and (args.tier == "all" or m["tier"] == args.tier)]
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    client = Client(email, password)
    for job in jobs:
        dest = out / f"artwork-{job['id']}.png"
        if dest.exists() and dest.stat().st_size > 10_000:
            print("skip", dest.name)
            continue
        prompt = STYLE.format(concept=job["concept"])
        item = client.generate(prompt, args.ratio)[0]
        print("queued", job["id"], item["id"], flush=True)
        done = client.wait(item["id"])
        url = done["images"][0]["url"]
        client.download(url, dest)
        print("saved", dest, dest.stat().st_size, flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
