#!/usr/bin/env python3
"""Bone & Ink — Phase 1 prototype generator.
Renders 4 iPhone-size HTML screens; each is imported by OpenPencil CLI to .fig then exported to PNG.
Chinese glyphs are SVG paths (no font dependency); English text uses bundled Inter.
"""
from pathlib import Path

OUT = Path(__file__).resolve().parent

INK = "#1C1B18"
MUTED = "#5B574F"
CINNABAR = "#B23A2A"
CELADON = "#2E6B62"
PAPER = "#F7F3EA"
CARD = "#FFFFFF"
LINE = "#E2DACB"
WARM = "#EFE9DC"

# ---------------------------------------------------------------- glyph paths (viewBox 0 0 100 100)
G = {
    "明": "M18,24 H40 V74 H18 Z M18,48 H40 M56,22 V78 M56,22 H78 V78 M56,42 H78 M56,58 H78",
    "休": "M36,18 L16,52 M28,38 V82 M64,18 V82 M42,42 H86 M64,42 L42,76 M64,42 L86,76",
    "月": "M36,20 C36,52 32,68 24,82 M36,20 H70 V82 M36,42 H70 M36,58 H70",
    "日": "M25,20 H75 V80 H25 Z M25,50 H75",
    "山": "M50,20 V80 M20,42 V80 M80,42 V80 M20,80 H80",
    "水": "M50,18 V82 M30,38 L50,52 L70,38 M28,62 L50,52 L72,62",
    "木": "M50,18 V82 M18,42 H82 M50,42 L24,76 M50,42 L76,76",
    "林": "M28,20 V80 M8,42 H48 M28,42 L10,74 M28,42 L46,74 M72,20 V80 M52,42 H92 M72,42 L54,74 M72,42 L90,74",
    "森": "M50,10 V36 M32,20 H68 M50,20 L36,36 M50,20 L64,36 M26,46 V86 M6,64 H46 M26,64 L10,84 M26,64 L42,84 M74,46 V86 M54,64 H94 M74,64 L58,84 M74,64 L90,84",
    "人": "M52,18 L18,82 M52,18 L84,82",
    "亻": "M42,18 L14,58 M32,38 V86",
    "从": "M34,20 L12,78 M34,20 L54,78 M72,20 L50,78 M72,20 L92,78",
    "众": "M50,12 L32,42 M50,12 L68,42 M28,52 L8,86 M28,52 L48,86 M72,52 L52,86 M72,52 L92,86",
    "大": "M50,18 L14,78 M50,18 L86,78 M22,52 H78",
    "立": "M50,18 V42 M22,42 H78 M34,42 L24,82 M66,42 L76,82 M50,42 V82",
    "本": "M50,14 V82 M18,42 H82 M50,42 L26,70 M50,42 L74,70 M30,76 H70",
    "末": "M50,26 V86 M12,24 H88 M50,24 L24,60 M50,24 L76,60 M50,58 H86",
    "门": "M18,24 H82 V82 M18,24 V82 M46,24 V82",
    "心": "M28,58 C28,36 48,32 48,52 C48,70 68,66 68,44 M24,68 C40,82 60,82 76,66",
    "口": "M26,28 H74 V76 H26 Z",
    "手": "M28,34 H72 M42,22 V78 M22,52 H78 M42,78 L64,58",
    "目": "M24,20 H76 V80 H24 Z M24,40 H76 M24,60 H76",
    "耳": "M28,24 H72 M36,24 V72 M60,24 V72 M28,44 H72 M28,64 H72",
    "见": "M24,24 H76 V68 H24 Z M24,44 H76 M44,68 L34,84 M56,68 L66,84",
    "言": "M50,16 V24 M24,30 H76 M36,44 H72 M30,60 H70 M42,44 V80 M42,60 H66",
    "春": "M24,22 H76 M36,38 H70 M24,54 H76 M50,16 V38 M40,70 L28,86 M60,70 L72,86",
    "雨": "M18,18 H82 V70 H18 Z M18,36 H82 M36,18 V82 M64,18 V82",
    "云": "M30,30 H70 M40,22 V30 M22,50 H78 M36,50 C36,68 64,68 64,50",
    "风": "M22,22 H78 V70 H22 Z M40,22 V70 M60,22 V70 M22,46 H78",
    "星": "M26,20 H74 V60 H26 Z M26,40 H74 M38,60 L30,82 M62,60 L70,82",
    "川": "M22,24 V80 M50,18 V80 M78,24 V80",
    "石": "M18,22 H70 V46 H18 Z M46,46 L30,82 M70,46 L50,82 M62,30 H74",
    "土": "M30,32 H70 M50,20 V76 M20,76 H80",
    "好": "M24,22 L8,56 M16,40 V84 M56,20 H88 V60 H56 Z M56,40 H88 M72,60 V84 M56,84 H88",
    "安": "M50,12 V24 M20,26 H80 M32,26 L24,46 M68,26 L76,46 M40,50 H60 V82 H40 Z M28,82 H72",
}

ORACLE = {
    "明": "M28,32 A14,14 0 1,0 28,60 A14,14 0 1,0 28,32 M26,46 H30 M68,26 C56,34 56,66 68,74 C76,64 76,36 68,26 Z",
    "休": "M30,26 V68 M30,36 L18,50 M66,22 V78 M66,38 L48,26 M66,38 L84,26 M66,62 L50,76 M66,62 L82,76",
    "月": "M64,18 C36,30 36,70 64,82 C74,66 74,34 64,18 Z M48,50 H64",
    "日": "M50,22 A20,20 0 1,0 50,62 A20,20 0 1,0 50,22 M50,42 H50",
    "木": "M50,20 V80 M50,42 L20,24 M50,42 L80,24 M50,60 L22,78 M50,60 L78,78",
}


def glyph(ch, size=80, color=INK, sw=3.0, opacity=1.0):
    d = G.get(ch, G["日"])
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 100 100" style="opacity:{opacity}">'
            f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw}" '
            f'stroke-linecap="round" stroke-linejoin="round"/></svg>')


def oracle(ch, size=80, color=INK, sw=2.4, opacity=1.0):
    d = ORACLE.get(ch, ORACLE["日"])
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 100 100" style="opacity:{opacity}">'
            f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw}" '
            f'stroke-linecap="round" stroke-linejoin="round"/></svg>')


def grid(size, opacity=0.10):
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 100 100" '
            f'style="position:absolute;left:0;top:0">'
            f'<rect x="1" y="1" width="98" height="98" fill="none" stroke="{INK}" stroke-width="0.5" opacity="{opacity}"/>'
            f'<line x1="1" y1="1" x2="99" y2="99" stroke="{INK}" stroke-width="0.35" stroke-dasharray="2 3" opacity="{opacity}"/>'
            f'<line x1="99" y1="1" x2="1" y2="99" stroke="{INK}" stroke-width="0.35" stroke-dasharray="2 3" opacity="{opacity}"/>'
            f'<line x1="50" y1="1" x2="50" y2="99" stroke="{INK}" stroke-width="0.35" stroke-dasharray="2 3" opacity="{opacity}"/>'
            f'<line x1="1" y1="50" x2="99" y2="50" stroke="{INK}" stroke-width="0.35" stroke-dasharray="2 3" opacity="{opacity}"/>'
            f'</svg>')


def seal(label="Bone & Ink", size=54):
    """Cinnabar square seal with tiny English caption (seal square is pure geometry)."""
    return (f'<div style="width:{size}px;height:{size}px;background:{CINNABAR};border-radius:2px;'
            f'display:flex;align-items:center;justify-content:center">'
            f'<div style="width:{size-8}px;height:{size-8}px;border:1px solid rgba(255,255,255,0.65)">' 
            f'</div></div>')


CSS = f"""
*{{margin:0;padding:0;box-sizing:border-box}}
body{{background:#ffffff;font-family:Inter,sans-serif;-webkit-font-smoothing:antialiased}}
.phone{{width:393px;height:852px;background:{PAPER};position:relative;overflow:hidden;color:{INK}}}
.row{{display:flex;align-items:center}}
.between{{display:flex;align-items:center;justify-content:space-between}}
.kicker{{font-size:9px;letter-spacing:2.2px;color:{MUTED};font-weight:500}}
.micro{{font-size:9px;letter-spacing:0.6px;color:{MUTED}}}
.card{{background:{CARD};border:1px solid {LINE};border-radius:16px}}
.cin{{color:{CINNABAR}}}
.cel{{color:{CELADON}}}
.mono{{font-variant-numeric:tabular-nums}}
.pill{{border:1px solid {LINE};border-radius:99px;background:{CARD};padding:5px 11px;font-size:10px;letter-spacing:0.4px;color:{INK}}}
.pill-cin{{background:{CINNABAR};border:none;color:#ffffff}}
.dot{{width:5px;height:5px;border-radius:50%;background:{CINNABAR}}}
.hair{{height:1px;background:{LINE}}}
"""

def page(body):
    return f'<!DOCTYPE html><html><head><meta charset="utf-8"><style>{CSS}</style></head><body><div class="phone">{body}</div></body></html>'


# ---------------------------------------------------------------- screen 1: Explore Home
def screen1():
    themes = [
        ("Nature", "山 水", "MING · 15", CELADON),
        ("Human", "人 从", "14 / 15", CINNABAR),
        ("Home & Craft", "门 木", "12 / 15", CELADON),
        ("Philosophy", "明 心", "06 / 20", CINNABAR),
        ("Seasons", "春 雨", "03 / 15", CELADON),
    ]
    cards = ""
    for i, (name, chars, cnt, accent) in enumerate(themes):
        cs = chars.split()
        icon = (glyph(cs[0], 26, accent, 3.2) if len(cs) == 1 else
                f'<span style="display:flex;gap:1px">{glyph(cs[0],22,accent,3.2)}{glyph(cs[1],22,accent,3.2)}</span>')
        w = "167" if i < 2 else "111"
        cards += f"""
        <div style="width:{w}px;height:104px;background:{CARD};border:1px solid {LINE};border-radius:14px;padding:12px 13px;display:flex;flex-direction:column;justify-content:space-between">
          <div class="between"><div style="font-size:13px;font-weight:500;color:{INK}">{name}</div><div class="mono" style="font-size:9px;color:{MUTED}">{cnt}</div></div>
          <div>{icon}</div>
          <div class="hair"></div>
          <div class="micro">Explore characters</div>
        </div>"""
    return page(f"""
    <div style="padding:30px 24px 0">
      <div class="between">
        <div>
          <div style="font-size:27px;font-weight:500;letter-spacing:0.4px">Bone &amp; Ink</div>
          <div class="kicker" style="margin-top:5px">LIVING CHINESE CHARACTERS</div>
        </div>
        <div class="row" style="gap:9px">
          <div class="pill pill-cin">Pro</div>
          <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="{MUTED}" stroke-width="1.5"><circle cx="12" cy="12" r="3.2"/><path d="M12 2 V5 M12 19 V22 M2 12 H5 M19 12 H22 M4.9 4.9 L7 7 M17 17 L19.1 19.1 M19.1 4.9 L17 7 M7 17 L4.9 19.1"/></svg>
        </div>
      </div>
    </div>

    <div style="margin:22px 20px 0;height:206px;background:{CARD};border:1px solid {LINE};border-radius:18px;display:flex;overflow:hidden">
      <div style="width:168px;position:relative;display:flex;align-items:center;justify-content:center;background:{WARM}">
        {grid(168,0.09)}
        <div style="position:absolute;opacity:0.11">{oracle('明',128,INK,2.6)}</div>
        <div style="position:relative">{glyph('明',98,INK,3.0)}</div>
      </div>
      <div style="flex:1;padding:18px 16px;display:flex;flex-direction:column;justify-content:space-between">
        <div class="row" style="justify-content:space-between">
          <div class="kicker">GLYPH OF THE DAY</div>
          {seal('Bone & Ink',30)}
        </div>
        <div>
          <div style="font-size:19px;font-weight:500">Ming <span class="cin">·</span> Bright</div>
          <div class="micro" style="margin-top:6px">SUN + MOON → CLARITY</div>
        </div>
        <div class="pill" style="text-align:center;letter-spacing:0.2px">Explore evolution →</div>
      </div>
    </div>

    <div style="padding:22px 20px 0">
      <div class="between"><div class="kicker">EXPLORE BY THEME</div><div class="micro mono">5 collections</div></div>
      <div style="display:flex;flex-wrap:wrap;gap:10px;margin-top:13px">{cards}</div>
    </div>

    <div style="position:absolute;left:20px;right:20px;bottom:22px">
      <div class="hair"></div>
      <div class="row between" style="margin-top:10px">
        <div class="micro mono">15 of 80 characters free</div>
        <div class="row" style="gap:6px"><div class="dot"></div><div class="micro">Daily glyph ready</div></div>
      </div>
    </div>
    """)


# ---------------------------------------------------------------- screen 2: Glyph Stage
def stage_glyph(era, size):
    if era == "Oracle": return oracle('明', size, INK, 2.6)
    if era == "Bronze": return (f'<svg width="{size}" height="{size}" viewBox="0 0 100 100">'
        '<path d="M22,30 H44 V68 H22 Z M22,49 H44 M66,24 C56,36 56,64 66,76 C75,62 75,38 66,24 Z" fill="none" '
        f'stroke="{INK}" stroke-width="3.2" stroke-linecap="round"/></svg>')
    if era == "Seal": return (f'<svg width="{size}" height="{size}" viewBox="0 0 100 100">'
        '<path d="M20,28 H42 V72 H20 Z M20,50 H42 M58,24 V76 M58,24 H76 V76 M58,44 H76 M58,60 H76" fill="none" '
        f'stroke="{INK}" stroke-width="3.2" stroke-linecap="round"/></svg>')
    return glyph('明', size, INK, 3.0)


def screen2():
    eras = [
        ("Oracle", "~1200 BCE", "Sun circle + crescent moon"),
        ("Bronze", "~800 BCE", "Lines thicken in cast metal"),
        ("Seal", "~220 BCE", "Qin standardization locks balance"),
        ("Modern", "Today", "Sun + Moon in crisp balance"),
    ]
    ticks = ""
    for i, (era, yr, note) in enumerate(eras):
        active = i == 3
        ticks += f"""
        <div style="width:78px;display:flex;flex-direction:column;align-items:center;gap:5px">
          <div style="width:8px;height:8px;border-radius:50%;background:{CINNABAR if active else LINE}"></div>
          <div style="font-size:10px;font-weight:{600 if active else 400};color:{INK if active else MUTED}">{era}</div>
          <div class="mono" style="font-size:8px;color:{MUTED}">{yr}</div>
        </div>"""
    return page(f"""
    <div style="padding:24px 20px 0" class="between">
      <div class="row" style="gap:12px">
        <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="{INK}" stroke-width="1.7"><path d="M15 4 L7 12 L15 20"/></svg>
        <div style="font-size:15px;font-weight:500">Ming <span class="micro">· Bright</span></div>
      </div>
      <div class="row" style="gap:8px">
        <div class="pill">S / T</div>
        <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke={INK!r} stroke-width="1.6"><path d="M12 20 C5 15 3 10 6 6 C9 3 11 6 12 7 C13 6 15 3 18 6 C21 10 19 15 12 20 Z"/></svg>
        <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke={INK!r} stroke-width="1.6"><circle cx="18" cy="5" r="2.5"/><circle cx="6" cy="12" r="2.5"/><circle cx="18" cy="19" r="2.5"/><path d="M8.2 10.8 L15.8 6.2 M8.2 13.2 L15.8 17.8"/></svg>
      </div>
    </div>

    <div style="width:290px;height:290px;margin:18px auto 0;position:relative;background:{CARD};border:1px solid {LINE};border-radius:8px;display:flex;align-items:center;justify-content:center">
      {grid(290,0.10)}
      <div style="position:relative">{stage_glyph('Modern',196)}</div>
      <div class="pill" style="position:absolute;right:10px;top:10px">Glyph / Artwork</div>
      <div class="micro mono" style="position:absolute;left:12px;bottom:10px">04 STAGES</div>
    </div>

    <div style="margin:16px 22px 0">
      <div class="pill" style="background:{WARM};border:none;text-align:center;font-size:10px">SUN &nbsp;+&nbsp; MOON &nbsp;→&nbsp; BRIGHT</div>
      <div class="kicker" style="margin-top:14px">3000 YEARS OF FORM</div>
      <div class="row" style="margin-top:10px;justify-content:space-between">{ticks}</div>
      <div class="hair" style="margin-top:8px"></div>
      <div class="micro" style="margin-top:9px;line-height:1.5">Crisp geometric balance: the sun on the left, the moon on the right.</div>
    </div>

    <div style="margin:16px 20px 0;padding:14px 16px;background:{CARD};border:1px solid {LINE};border-radius:14px">
      <div class="row between">
        <div class="kicker">POETIC ECHO</div>
        <div class="pill" style="padding:3px 9px">♪ Listen</div>
      </div>
      <div style="font-size:13px;font-style:italic;color:{INK};margin-top:9px;line-height:1.5">"Raise my head, I watch the bright moon."</div>
      <div class="micro" style="margin-top:5px">Li Bai · Tang Dynasty</div>
    </div>

    <div style="margin:12px 20px 0;padding:12px 16px;border:1px solid {LINE};border-radius:12px" class="row between">
      <div style="font-size:11px;color:{MUTED}">Tattoo &amp; Cultural Note</div>
      <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke={MUTED!r} stroke-width="1.7"><path d="M6 9 L12 15 L18 9"/></svg>
    </div>
    """)


# ---------------------------------------------------------------- screen 3: Radical Sandbox
def screen3():
    family = [
        ("林", "Forest", CELADON), ("森", "Woods", INK),
        ("休", "Rest", CINNABAR), ("本", "Root", CELADON), ("末", "Tip", INK),
    ]
    chips = ""
    for ch, en, accent in family:
        chips += f"""
        <div style="width:63px;height:85px;background:{CARD};border:1px solid {LINE};border-radius:11px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:7px">
          {glyph(ch,32,accent,3.2)}
          <div style="font-size:9px;color:{MUTED}">{en}</div>
        </div>"""
    return page(f"""
    <div style="padding:30px 24px 0">
      <div class="kicker">RADICAL SANDBOX</div>
      <div style="font-size:25px;font-weight:500;margin-top:6px">Build a character</div>
      <div class="micro" style="margin-top:6px">Tap or drag two forms together</div>
    </div>

    <div style="margin:20px 20px 0;height:180px;background:{CARD};border:1px solid {LINE};border-radius:16px;display:flex;align-items:center;justify-content:center;position:relative">
      <div style="position:absolute;inset:0;opacity:0.6">{grid(180,0.06)}</div>
      <div style="display:flex;align-items:center;gap:16px;position:relative">
        <div style="width:76px;height:76px;border:1px solid {LINE};border-radius:12px;display:flex;align-items:center;justify-content:center">{glyph('亻',52,CELADON,3.4)}</div>
        <div style="font-size:21px;color:{CINNABAR}">+</div>
        <div style="width:76px;height:76px;border:1px solid {LINE};border-radius:12px;display:flex;align-items:center;justify-content:center">{glyph('木',52,INK,3.4)}</div>
        <div style="font-size:21px;color:{MUTED}">↔</div>
        <div style="width:86px;height:86px;border:1px solid {CINNABAR};border-radius:12px;display:flex;align-items:center;justify-content:center;background:{PAPER}">{glyph('休',58,CINNABAR,3.4)}</div>
      </div>
      <div class="micro mono" style="position:absolute;right:12px;bottom:10px">PERSON + TREE</div>
    </div>

    <div style="padding:24px 20px 0" class="between">
      <div class="kicker">RADICAL FAMILY</div>
      <div class="pill" style="padding:3px 9px">5 related</div>
    </div>

    <div style="margin:14px 20px 0;position:relative;height:322px">
      <svg width="353" height="322" style="position:absolute;left:0;top:0">
        <path d="M176,52 L176,105 M176,105 L44,160 M176,105 L114,160 M176,105 L176,160 M176,105 L238,160 M176,105 L308,160" fill="none" stroke="{LINE}" stroke-width="1.5" stroke-dasharray="4 4"/>
      </svg>
      <div style="position:absolute;left:126px;top:4px;width:100px;height:86px;background:{WARM};border:1px solid {LINE};border-radius:14px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:5px">
        {glyph('木',40,INK,3.2)}
        <div class="micro" style="font-size:8px">TREE</div>
      </div>
      <div style="position:absolute;left:0;top:160px;display:flex;gap:7px">{chips}</div>
    </div>

    <div style="position:absolute;left:20px;right:20px;bottom:22px">
      <div class="hair"></div>
      <div class="micro" style="margin-top:9px">Every derivative links back to one living root.</div>
    </div>
    """)


# ---------------------------------------------------------------- screen 4: Share & Paywall
def screen4():
    grid_chars = list("日月山水火木林森雨云风星川石土人大立休从众见言心手目耳口走舞门家室舟车刀弓皿玉丝网衣书琴灯明好安信和仁道静思忘悟爱友乐真善空梦光影春夏秋冬旦暮昔今年岁朝夕时长")
    mini = ""
    for i, ch in enumerate(grid_chars[:80]):
        locked = i >= 15
        mini += f'<div style="width:31px;height:31px;border:1px solid {LINE};display:flex;align-items:center;justify-content:center;background:{CARD if not locked else PAPER}">{glyph(ch,22,INK if not locked else LINE,3.0,1.0 if not locked else 0.75)}</div>'
    return page(f"""
    <div style="padding:26px 20px 0" class="between">
      <div style="font-size:17px;font-weight:500">Share Studio</div>
      <div class="row" style="gap:6px"><div class="pill">3:4</div><div class="pill" style="border-color:{CINNABAR};color:{CINNABAR}">9:16</div></div>
    </div>

    <div style="margin:16px 20px 0;display:flex;gap:12px">
      <div style="width:212px;height:282px;background:{PAPER};border:1px solid {LINE};position:relative;display:flex;flex-direction:column;align-items:center;justify-content:center;overflow:hidden">
        {grid(212,0.08)}
        <div style="position:absolute;right:11px;top:11px">{seal(size=34)}</div>
        <div>{glyph('明',104,INK,3.0)}</div>
        <div style="font-size:12px;font-weight:500;margin-top:4px">Ming · Bright</div>
        <div class="micro" style="margin-top:5px">SUN + MOON</div>
        <div class="hair" style="width:120px;margin-top:11px"></div>
        <div class="micro" style="margin-top:9px;letter-spacing:1px">BONE &amp; INK</div>
      </div>
      <div style="flex:1;display:flex;flex-direction:column;gap:9px">
        <div class="pill" style="text-align:center">Paper Light</div>
        <div class="pill" style="text-align:center;border-color:{INK}">Midnight Ink</div>
        <div class="pill" style="text-align:center">Oracle outline</div>
        <div class="pill" style="text-align:center">Artwork mode</div>
        <div class="pill pill-cin" style="text-align:center;margin-top:auto">Export card →</div>
        <div class="micro" style="text-align:center;line-height:1.4">Drag for ±6° parallax</div>
      </div>
    </div>

    <div class="hair" style="margin:20px 20px 0"></div>

    <div style="padding:18px 20px 0">
      <div class="kicker">THE COMPLETE COLLECTION</div>
      <div style="font-size:19px;font-weight:500;margin-top:7px">80 curated characters</div>
      <div style="display:flex;flex-wrap:wrap;gap:0;margin-top:13px">{mini}</div>
      <div class="row" style="gap:9px;margin-top:11px">
        <div class="dot"></div><div class="micro">15 clear today</div>
        <div style="width:7px;height:7px;border-radius:50%;background:{LINE}"></div>
        <div class="micro mono">65 waiting</div>
      </div>
    </div>

    <div style="position:absolute;left:20px;right:20px;bottom:18px">
      <div style="display:flex;flex-direction:column;gap:7px">
        <div class="micro">✓ Full radical family graph &amp; 4-stage evolution</div>
        <div class="micro">✓ Watermark-free 3:4 &amp; 9:16 SVG export</div>
        <div class="micro">✓ Paper Light &amp; Midnight Ink themes</div>
      </div>
      <div style="height:42px;background:{CINNABAR};border-radius:11px;color:#ffffff;display:flex;align-items:center;justify-content:center;font-size:15px;font-weight:600;margin-top:13px">$7.99 — Buy Once</div>
      <div class="micro" style="margin-top:8px;text-align:center;line-height:1.4">80 curated characters at launch · expanding free with future updates</div>
    </div>
    """)


for file, fn in [
    ("01-explore-home.html", screen1),
    ("02-glyph-stage.html", screen2),
    ("03-radical-sandbox.html", screen3),
    ("04-share-and-paywall.html", screen4),
]:
    (OUT / file).write_text(fn(), encoding="utf-8")
    print("wrote", file)
