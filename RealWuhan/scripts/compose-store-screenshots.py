#!/usr/bin/env python3
"""Compose App Store screenshots from raw CI captures.

Raw simctl screenshots are 1320x2868 Pro Max captures. This script rebuilds
each one into a 1320x2868 marketing shot: warm background, large headline,
device-shaped panel with the raw UI inset, numbered callout badges with
leader lines, and a bottom caption. Output is RGB PNG (no alpha), which is
what App Store Connect requires.

Usage:
  python3 scripts/compose-store-screenshots.py RAW_DIR OUT_DIR
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 1320, 2868
BG = (247, 244, 238)          # DesignSystem canvas (light)
INK = (28, 31, 36)
MUTED = (105, 110, 118)
ACCENT = (168, 58, 40)        # DesignSystem accent
RIVER = (12, 107, 99)
CARD = (255, 255, 255)
BADGE_BG = (245, 226, 219)
LINE = (203, 196, 186)

BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
REG = "/System/Library/Fonts/Helvetica.ttc"


def font(path, size):
    return ImageFont.truetype(path, size)


def text_wrapped(draw, text, xy, fnt, fill, max_width, line_gap=10):
    x, y = xy
    words = text.split()
    line = ""
    for word in words:
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=fnt) <= max_width:
            line = trial
        else:
            if line:
                draw.text((x, y), line, font=fnt, fill=fill)
                y += fnt.size + line_gap
            line = word
    if line:
        draw.text((x, y), line, font=fnt, fill=fill)
        y += fnt.size + line_gap
    return y


def rounded(draw, box, radius, fill, outline=None, width=1):
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline, width=width)


def compose(raw_path, out_path, eyebrow, headline, caption, callouts):
    raw = Image.open(raw_path).convert("RGB")
    # Raw capture is 1320x2868; inset it into a device panel with visible bezel.
    panel_w = 1000
    panel_h = int(raw.height * panel_w / raw.width)
    raw = raw.resize((panel_w, panel_h), Image.LANCZOS)

    img = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(img)

    # Brand rule at the top.
    draw.rounded_rectangle((96, 96, 196, 104), radius=4, fill=ACCENT)

    eyebrow_f = font(BOLD, 30)
    draw.text((96, 134), eyebrow.upper(), font=eyebrow_f, fill=ACCENT)

    head_f = font(BOLD, 80)
    y = text_wrapped(draw, headline, (96, 172), head_f, INK, W - 192, line_gap=4)

    # Device panel with soft shadow (drawn as offset rounded rectangles).
    panel_x = (W - panel_w) // 2
    panel_y = y + 40
    shadow = 18
    rounded(draw, (panel_x + shadow // 2, panel_y + shadow, panel_x + panel_w + shadow // 2, panel_y + panel_h + shadow), 56, (224, 218, 208))
    rounded(draw, (panel_x - 10, panel_y - 10, panel_x + panel_w + 10, panel_y + panel_h + 10), 62, (36, 40, 46))
    img.paste(raw, (panel_x, panel_y))
    # Rounded corners on the pasted capture via mask.
    mask = Image.new("L", (panel_w, panel_h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, panel_w, panel_h), radius=52, fill=255)
    frame = Image.new("RGB", (panel_w, panel_h), BG)
    frame.paste(raw, (0, 0), mask)
    img.paste(frame, (panel_x, panel_y))

    # Callout badges: (number, text, anchor_x, anchor_y, badge_x, badge_y)
    badge_r = 34
    badge_f = font(BOLD, 32)
    label_f = font(BOLD, 34)
    small_f = font(REG, 26)
    for number, label, ax, ay, bx, by in callouts:
        ax = panel_x + ax
        ay = panel_y + ay
        bx = panel_x + bx
        by = panel_y + by
        draw.line((ax, ay, bx, by), fill=ACCENT, width=5)
        draw.ellipse((ax - 9, ay - 9, ax + 9, ay + 9), fill=ACCENT)
        rounded(draw, (bx - badge_r, by - badge_r, bx + badge_r, by + badge_r), badge_r, ACCENT)
        num = str(number)
        nw = draw.textlength(num, font=badge_f)
        draw.text((bx - nw / 2, by - badge_f.size / 2 - 4), num, font=badge_f, fill=CARD)
        tw = draw.textlength(label, font=label_f)
        # Keep the pill inside the canvas; flip to the left of the badge when
        # the label would otherwise run off the right edge.
        if bx + badge_r + 18 + tw + 14 <= W - 60:
            lx = bx + badge_r + 18
        else:
            lx = bx - badge_r - 18 - tw - 14
        lx = max(60, min(lx, W - tw - 74))
        # White pill behind the label keeps it readable over the app UI.
        draw.rounded_rectangle(
            (lx - 14, by - 36, lx + tw + 14, by + 36), radius=20, fill=CARD
        )
        draw.text((lx, by - 24), label, font=label_f, fill=INK)

    # Bottom caption band.
    cap_y = panel_y + panel_h + 92
    if cap_y < H - 150:
        draw.rounded_rectangle((96, cap_y, 1224, cap_y + 4), radius=2, fill=RIVER)
        cap_f = font(REG, 40)
        text_wrapped(draw, caption, (96, cap_y + 36), cap_f, MUTED, W - 192, line_gap=12)

    img.save(out_path, "PNG", optimize=True)
    print(f"{os.path.basename(out_path)}  {W}x{H}")


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    raw_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)

    def raw(name):
        return os.path.join(raw_dir, f"{name}-light.png")

    # Coordinates are relative to the device panel (1116 px wide).
    shots = [
        ("01-home", raw("home"),
         "OFFLINE CITY GUIDE", "Wuhan, fully loaded.\nNo signal needed.",
         "101 stories, 40 places and the metro map — all inside the app.",
         [(1, "101 local stories", 470, 700, 760, 560),
          (2, "Search everything", 430, 240, 760, 150)]),
        ("02-stories", raw("stories"),
         "STORIES", "Read it from\nthe street.",
         "Written and checked on the ground, with dates for every fact.",
         [(1, "Last-checked dates", 470, 700, 760, 560)]),
        ("03-places", raw("places"),
         "PLACES", "Know before\nyou go.",
         "Hours, tickets, metro exits and which cards locals actually use.",
         [(1, "English OK badge", 200, 420, 600, 300),
          (2, "Payment methods", 265, 600, 640, 720)]),
        ("04-map", raw("places-map"),
         "OFFLINE MAP", "The whole city\nin your pocket.",
         "Streets, rivers and English place names render with no network.",
         [(1, "English labels", 560, 900, 860, 760)]),
        ("05-survival", raw("survival"),
         "SURVIVAL", "Land prepared.\nNot guessing.",
         "Metro, phrases, SIM cards, payment and what to eat — all offline.",
         [(1, "Phrases you can point at", 470, 800, 760, 660)]),
        ("06-plan", raw("plan"),
         "DAY PLANNER", "Build a trip.\nShare the plan.",
         "Group places by day, then send the whole itinerary as plain text.",
         [(1, "Three days, planned", 470, 620, 760, 480)]),
    ]

    for name, path, eyebrow, headline, caption, callouts in shots:
        if not os.path.isfile(path):
            print(f"SKIP {name}: missing {path}", file=sys.stderr)
            continue
        compose(path, os.path.join(out_dir, f"{name}.png"), eyebrow, headline, caption, callouts)


if __name__ == "__main__":
    main()
