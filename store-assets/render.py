#!/usr/bin/env python3
"""Render annotated store screenshots from manifest.json using Edge headless.

Each shot crops a region of the raw capture (crop = [x, y, w, h] in raw
pixels) and overlays rings at boxes given in the same raw-pixel space, so
annotations stay glued to the UI element they point at.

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

from PIL import Image

ROOT = Path(__file__).resolve().parent
EDGE = "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
W, H = 1320, 2868
STAGE_MAX_W = 1140
STAGE_MAX_H = 2120

DEFAULTS = {
    "ring": None,
    "on_accent": "#FFFFFF",
    "stage_border": "color-mix(in srgb, var(--ink) 14%, transparent)",
    "stage_shadow": "0 36px 80px -34px rgba(0, 0, 0, 0.45)",
}


def html_escape(v: str) -> str:
    return v.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def shot_body(shot: dict, base: Path, annot_style: str = "rings") -> tuple[str, int, int, str, str]:
    src = base / shot["source"]
    im = Image.open(src).convert("RGB")
    if shot.get("crop"):
        x, y, cw, ch = shot["crop"]
    else:
        x, y, cw, ch = 0, 0, im.width, im.height
    if x < 0 or y < 0 or x + cw > im.width or y + ch > im.height:
        raise SystemExit(f"{shot['source']}: crop {shot['crop']} outside {im.size}")
    cropped = im.crop((x, y, x + cw, y + ch))
    scale = min(STAGE_MAX_W / cw, STAGE_MAX_H / ch)
    stage_w, stage_h = round(cw * scale), round(ch * scale)
    buf = io.BytesIO()
    cropped.save(buf, format="PNG", optimize=True)
    data = base64.b64encode(buf.getvalue()).decode()

    overlays: list[str] = []
    legend: list[str] = []
    for i, ann in enumerate(shot.get("anns", []), 1):
        if annot_style == "text":
            legend.append(f'<div class="item"><span class="num">{i}</span>{html_escape(ann["label"])}</div>')
            continue
        bx, by, bw, bh = ann["box"]
        if bx < x or by < y or bx + bw > x + cw or by + bh > y + ch:
            raise SystemExit(f"{shot['source']}: annotation {i} box {ann['box']} crosses crop {shot['crop']}")
        left = (bx - x) / cw * 100
        top = (by - y) / ch * 100
        width = bw / cw * 100
        height = bh / ch * 100
        cls = "ring circle" if ann.get("shape") == "circle" else "ring"
        overlays.append(
            f'<div class="{cls}" style="left:{left:.3f}%;top:{top:.3f}%;width:{width:.3f}%;height:{height:.3f}%"></div>'
        )
        if ann.get("tag"):
            tx, ty = ann["tag"]
            cx = (tx - x) / cw * 100
            cy = (ty - y) / ch * 100
        else:
            corner = ann.get("at", "tl")
            cx = left if corner[1] == "l" else left + width
            cy = top if corner[0] == "t" else top + height
        overlays.append(
            f'<div class="tag" style="left:{cx:.3f}%;top:{cy:.3f}%">{i}</div>'
        )
        legend.append(f'<div class="item"><span class="num">{i}</span>{html_escape(ann["label"])}</div>')

    legend_html = f'<div class="legend">{"".join(legend)}</div>' if legend else ""
    return "".join(overlays), stage_w, stage_h, f"data:image/png;base64,{data}", legend_html


def render_app(slug: str, only: set[str] | None) -> None:
    manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))[slug]
    tpl = (ROOT / "template.html").read_text(encoding="utf-8")
    out_dir = ROOT / slug / "out"
    out_dir.mkdir(parents=True, exist_ok=True)
    shots = manifest["shots"]
    total = len(shots)
    annot_style = manifest.get("annot_style", "rings")
    if manifest.get("logo"):
        logo_b64 = base64.b64encode((ROOT / manifest["logo"]).read_bytes()).decode()
        mark_html = f'<img src="data:image/png;base64,{logo_b64}" alt="">'
        mark_class = " logo"
    else:
        mark_html = html_escape(manifest.get("mark", ""))
        mark_class = ""
    for index, shot in enumerate(shots, 1):
        if only and shot["file"] not in only:
            continue
        overlays, stage_w, stage_h, img_uri, legend_html = shot_body(shot, ROOT, annot_style)
        if annot_style == "text":
            top_legend = legend_html.replace('class="legend"', 'class="legend top"')
            legend_html = ""
        else:
            top_legend = ""
        values = {
            "ACCENT": manifest.get("accent", "#B23A2A"),
            "ON_ACCENT": manifest.get("on_accent", DEFAULTS["on_accent"]),
            "RING": manifest.get("ring") or manifest.get("accent", "#B23A2A"),
            "RING_W": manifest.get("ring_width", "9px"),
            "RING_GLOW": manifest.get("ring_glow", "15px"),
            "NUM_INK": manifest.get("num_ink", "#FFFFFF"),
            "BG": manifest.get("background", "#F7F3EA"),
            "INK": manifest.get("ink", "#1C1B18"),
            "SECONDARY": manifest.get("secondary", "#5B574F"),
            "STAGE_BORDER": manifest.get("stage_border", DEFAULTS["stage_border"]),
            "STAGE_SHADOW": manifest.get("stage_shadow", DEFAULTS["stage_shadow"]),
            "MARK": mark_html,
            "MARK_CLASS": mark_class,
            "BRAND": html_escape(manifest.get("brand", "")),
            "SLOGAN": html_escape(manifest.get("slogan", "")),
            "TITLE": shot["title"],
            "IMG": img_uri,
            "STAGE_W": str(stage_w),
            "STAGE_H": str(stage_h),
            "OVERLAYS": overlays,
            "TOP_LEGEND": top_legend,
            "LEGEND": legend_html,
            "CAPTION": html_escape(shot.get("caption", "")),
            "FOOTER_LEFT": html_escape(manifest.get("footer", "")),
            "FOOTER_RIGHT": f"{index:02d} / {total:02d}",
        }
        html = tpl
        for key, val in values.items():
            html = html.replace("{{" + key + "}}", val)
        with tempfile.NamedTemporaryFile("w", suffix=".html", delete=False, encoding="utf-8") as fh:
            fh.write(html)
            html_path = fh.name
        out_png = out_dir / shot["file"]
        subprocess.run([
            EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--allow-file-access-from-files", "--force-device-scale-factor=1",
            f"--window-size={W},{H}", f"--screenshot={out_png}", f"file://{html_path}",
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        Path(html_path).unlink(missing_ok=True)
        print("wrote", out_png, f"stage={stage_w}x{stage_h}")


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
