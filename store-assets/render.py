#!/usr/bin/env python3
"""Render annotated store screenshots from manifest.json using Edge headless.

Usage:
  python3 store-assets/render.py boneandink
  python3 store-assets/render.py boneandink --shots 01-explore.png
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent
EDGE = "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
W, H = 1320, 2868
CROP_TOP, CROP_BOTTOM = 110, 100


def html_escape(v: str) -> str:
    return v.replace("&", "&amp;").replace('"', "&quot;")


def shot_body(shot: dict, base: Path, crop_top: int = CROP_TOP, crop_bottom: int = CROP_BOTTOM) -> str:
    src = base / shot["source"]
    im = ImageOps.exif_transpose(Image.open(src)).convert("RGB")
    # 准则红线①「能局部绝不整窗」：shot 可给 crop=[left,top,right,bottom]（原图像素）只取卖点区并放大。
    # 比例尽量贴舞台 960×1934（0.496），否则 object-fit:cover 会再裁掉一圈、把标注和文字切半。
    box = shot.get("crop")
    cropped = im.crop(tuple(box)) if box else im.crop((0, crop_top, im.width, im.height - crop_bottom))
    buf = io.BytesIO()
    cropped.save(buf, format="PNG", optimize=True)
    data = base64.b64encode(buf.getvalue()).decode()
    ring = shot.get("ring") or {}
    ring_html = ""
    if ring:
        style = "".join(f"{k}:{ring[k]};" for k in ("left", "top", "width", "height") if k in ring)
        ring_html = f'<div class="ring" style="{style}"></div>'
    pos = shot.get("badgePos") or {"right": "4%", "top": "4%"}
    bstyle = "".join(f"{k}:{pos[k]};" for k in ("left", "right", "top", "bottom") if k in pos)
    return (f'<div class="stage-slot"><div class="stage">'
            f'<img src="data:image/png;base64,{data}">{ring_html}'
            f'<div class="badge" style="{bstyle}">{html_escape(shot["badge"])}</div>'
            f'</div></div>')


def family_body(shot: dict, base: Path) -> str:
    cells = "".join(f'<div class="promise">{html_escape(p)}</div>' for p in shot.get("promises", []))
    return f'<div class="promises">{cells}</div>'


def render_app(slug: str, only: set[str] | None) -> None:
    manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))[slug]
    canvas = manifest.get("canvas") or [W, H]
    tpl = (ROOT / manifest.get("template", "template.html")).read_text(encoding="utf-8")
    crop_top = manifest.get("cropTop", CROP_TOP)
    crop_bottom = manifest.get("cropBottom", CROP_BOTTOM)
    out_dir = ROOT / slug / "out"
    out_dir.mkdir(parents=True, exist_ok=True)
    for shot in manifest["shots"]:
        if only and shot["file"] not in only:
            continue
        is_family = shot.get("kind") == "family"
        body = family_body(shot, ROOT) if is_family else shot_body(shot, ROOT, crop_top, crop_bottom)
        html = (tpl.replace("{{ACCENT}}", manifest.get("accent", "#B23A2A"))
                   .replace("{{BG}}", "#111210" if is_family else manifest.get("background", "#F7F3EA"))
                   .replace("{{INK}}", "#F7F3EA" if is_family else manifest.get("ink", "#1C1B18"))
                   .replace("{{SECONDARY}}", "#A7A298" if is_family else manifest.get("secondary", "#5B574F"))
                   .replace("{{BODY_CLASS}}", "family" if is_family else "")
                   .replace("{{MARK}}", "骨" if slug == "boneandink" else "R")
                   .replace("{{BRAND}}", html_escape("ROCKTIER" if is_family else manifest.get("brand", "")))
                   .replace("{{SLOGAN}}", html_escape("Quiet tools, offline by default." if is_family else manifest.get("slogan", "")))
                   .replace("{{TITLE}}", shot["title"])
                   .replace("{{BODY}}", body)
                   .replace("{{CAPTION}}", html_escape(shot.get("caption", "")))
                   .replace("{{FOOTER}}", html_escape(shot.get("footer", manifest.get("slogan", ""))))
                   .replace("{{FIT}}", shot.get("fit", manifest.get("fit", "cover"))))
        with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as fh:
            fh.write(html)
            html_path = fh.name
        out_png = out_dir / shot["file"]
        subprocess.run([
            EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--allow-file-access-from-files", "--force-device-scale-factor=1",
            f"--window-size={canvas[0]},{canvas[1]}", f"--screenshot={out_png}", f"file://{html_path}",
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        Path(html_path).unlink(missing_ok=True)
        print("wrote", out_png)
        if is_family and slug != "rocktier":
            family_dir = ROOT / "family"
            family_dir.mkdir(parents=True, exist_ok=True)
            (family_dir / shot["file"]).write_bytes(out_png.read_bytes())


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("slug")
    ap.add_argument("--shots", default="", help="comma-separated output filenames")
    args = ap.parse_args()
    only = {s.strip() for s in args.shots.split(",") if s.strip()} or None
    render_app(args.slug, only)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
