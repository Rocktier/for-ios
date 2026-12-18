#!/usr/bin/env python3
"""逐字核验 Resources/ShuowenSeal.ttf 的小篆形是否确为開元小篆该码位之形。

取字链（与 THIRD_PARTY_NOTICES.md §1.1 一致）：条目四种字头形（简体／正体／說文字头／
甲骨正体）→ Unicode `kSEAL_MCJK`
（SealSources.txt，Unicode-3.0）+ OpenCC `SealCharacters`／`SealVariants`（Apache-2.0，
其值即取自 kSEAL_MCJK）→ 篆书码位 U+3D000–U+3FC3F → 開元小篆 `glyphs/uXXXXX.svg`
（OFL-1.1，形体重描自陳昌治本《說文解字》公版扫描）。上游取回：
  gh api repos/frankslin/kaiyuan-small-seal-font/contents/glyphs  →  /tmp/ky/svg/uXXXXX.svg
  curl -sL https://www.unicode.org/Public/18.0.0/ucd/SealSources.txt  →  /tmp/ky/SealSources.txt

比形口径（为什么不能只看面积 IoU）：我们的库是单勾细线，開元 SVG 是毛笔粗轮廓填充，
两者墨量天然不同，面积 IoU 会系统性偏低，只当参考。主判据是「对称容差覆盖」——双方墨点
落在对方 r 像素邻域内的比例取较差一侧：同形不同粗细 → 高，异体／别字 → 低。数值仍不定的字
必须看本脚本 --sheet 出的对照大图人眼复核，脚本不替代人眼。

两个改脚本时别退回的坑：SVG 路径要按 viewBox `0 -880 1000 1000` 翻转 y 才是字体坐标；
摊平 pen 记录时 moveTo 必须重置起点，否则桥接边会让 even-odd 填充整片错乱。

Usage: python3 scripts/verify_seal_glyphs.py [--ky /tmp/ky] [--opencc /tmp] [--sheet ~/Downloads]
"""
import argparse
import json
import re
import sys
from collections import Counter, deque
from pathlib import Path

from fontTools.pens.recordingPen import RecordingPen
from fontTools.svgLib.path import parse_path
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
GLYPHS_JSON = ROOT / "Packages/BoneAndInkData/Sources/BoneAndInkData/Resources/glyphs.json"
SEAL_TTF = ROOT / "Resources/ShuowenSeal.ttf"
N = 96
RS = (4, 6, 8)
SEAL_LO, SEAL_HI = 0x3D000, 0x3FC3F

# ---------------------------------------------------------------- 取字链 ---


def tsv_set(path: Path) -> dict[str, set[str]]:
    """OpenCC 字典：key → 值集合（值以空格分隔，与 OpenCC 自身口径一致）。"""
    out: dict[str, set[str]] = {}
    if not path.exists():
        return out
    for ln in path.read_text(encoding="utf-8").splitlines():
        if ln.startswith("#") or not ln.strip():
            continue
        k, _, rest = ln.partition("\t")
        out.setdefault(k.strip(), set()).update(rest.split())
    return out


def seal_chain(ky: Path, opencc: Path):
    """返回 var（今字 → 說文正体／异体）与 rev（正体 → 候选篆码位）。

    rev 有两个来源，合并使用：OpenCC `SealCharacters.txt`（篆字 → 现代字，反转即得码位）与
    Unicode `kSEAL_MCJK`（篆码位 → 现代字，Unicode-3.0）。后者是前者的上游，两者一致时互校。
    """
    var = tsv_set(opencc / "SealVariants.txt")
    rev: dict[str, set[str]] = {}
    for seal_ch, moderns in tsv_set(opencc / "SealCharacters.txt").items():
        if len(seal_ch) == 1 and SEAL_LO <= ord(seal_ch) <= SEAL_HI:
            for m in moderns:
                rev.setdefault(m, set()).add(f"{ord(seal_ch):X}")
    for ln in (ky / "SealSources.txt").read_text(encoding="utf-8").splitlines():
        f = ln.split("\t")
        if len(f) >= 3 and f[1] == "kSEAL_MCJK":
            cp = f[0][2:]
            if SEAL_LO <= int(cp, 16) <= SEAL_HI:
                for hexcp in f[2].split():
                    rev.setdefault(chr(int(hexcp, 16)), set()).add(cp)
    return var, rev


def cps_for(forms, var, rev) -> list[str]:
    """一个条目的几种字头形（简体/正体/說文字头/甲骨正体）都试，候选码位取并集。"""
    cps: set[str] = set()
    for ch in forms:
        if not ch:
            continue
        for key in {ch} | var.get(ch, set()):
            cps |= rev.get(key, set())
    return sorted(c for c in cps if SEAL_LO <= int(c, 16) <= SEAL_HI)


# ---------------------------------------------------------------- 几何 ---


def flatten(recs) -> list[list[tuple[float, float]]]:
    """pen 记录 → 多边形轮廓，贝塞尔按 12 段采样，并翻转 y（字体 y 向上）。"""

    def cubic(p0, p1, p2, p3):
        out = []
        for i in range(1, 13):
            t = i / 12
            m = 1 - t
            out.append((m**3 * p0[0] + 3 * m * m * t * p1[0] + 3 * m * t * t * p2[0] + t**3 * p3[0],
                        m**3 * p0[1] + 3 * m * m * t * p1[1] + 3 * m * t * t * p2[1] + t**3 * p3[1]))
        return out

    def quad(p0, p1, p2):
        out = []
        for i in range(1, 13):
            t = i / 12
            m = 1 - t
            out.append((m * m * p0[0] + 2 * m * t * p1[0] + t * t * p2[0],
                        m * m * p0[1] + 2 * m * t * p1[1] + t * t * p2[1]))
        return out

    contours, cur, last = [], [], (0.0, 0.0)
    for op, args in recs:
        if op == "moveTo":
            if len(cur) > 2:
                contours.append(cur)
            last = args[0]
            cur = [last]
        elif op == "lineTo":
            cur.append(args[0])
            last = args[0]
        elif op == "curveTo":
            cur.extend(cubic(last, *args))
            last = args[-1]
        elif op == "qCurveTo":
            pts = list(args)
            if len(pts) == 2:
                cur.extend(quad(last, *pts))
            else:
                for i in range(len(pts) - 1):
                    a, b = pts[i], pts[i + 1]
                    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                    cur.extend(quad(last, a, b if i == len(pts) - 2 else mid))
                    last = b
            last = pts[-1]
        elif op == "closePath":
            if len(cur) > 2 and cur[-1] != cur[0]:
                cur.append(cur[0])
    if len(cur) > 2:
        contours.append(cur)
    return [[(x, -y) for x, y in c] for c in contours if len(c) > 2]


def contours_ttf(font: TTFont, ch: str) -> list[list[tuple[float, float]]]:
    """glyf 点列 → 轮廓（字体坐标，y 向上，不翻转）。子目组件递归展开。"""
    name = font.getBestCmap().get(ord(ch))
    if not name:
        return []
    glyf = font["glyf"]

    def walk(gname):
        g = glyf[gname]
        if g.numberOfContours < 0:
            out = []
            for comp in g.components:
                t = getattr(comp, "transform", (1, 0, 0, 1, 0, 0))
                a, b, c, d, e, f = (*t, 0, 0) if len(t) == 4 else t
                out += [[(a * x + c * y + e, b * x + d * y + f) for x, y in ct] for ct in walk(comp.glyphName)]
            return out
        coords, ends = g.getCoordinates(glyf)[:2]
        out, s = [], 0
        for en in ends:
            seg = list(coords[s:en + 1])
            seg.append(seg[0])
            out.append(seg)
            s = en + 1
        return out

    return walk(name)


def svg_contours(path: Path):
    d = "".join(re.findall(r'\bd="([^"]+)"', path.read_text(encoding="utf-8")))
    if not d:
        return None
    pen = RecordingPen()
    parse_path(d, pen)
    cs = flatten(pen.value)
    return cs or None


def grid(contours, n=N):
    """按外接框等比归一化后 even-odd 扫描线填成二值栅格 → (grid, 墨占比)。"""
    if not contours:
        return None, 0.0
    xs = [p[0] for c in contours for p in c]
    ys = [p[1] for c in contours for p in c]
    if not xs:
        return None, 0.0
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    s = min((n - 1) / max(x1 - x0, 1e-6), (n - 1) / max(y1 - y0, 1e-6))
    ox = (n - (x1 - x0) * s) / 2
    oy = (n - (y1 - y0) * s) / 2
    poly = [[((p[0] - x0) * s + ox, (p[1] - y0) * s + oy) for p in c] for c in contours]
    g = [[False] * n for _ in range(n)]
    for row in range(n):
        yc = row + 0.5
        cuts = []
        for c in poly:
            for (ax, ay), (bx, by) in zip(c, c[1:]):
                if ay != by and min(ay, by) <= yc < max(ay, by):
                    cuts.append(ax + (yc - ay) / (by - ay) * (bx - ax))
        cuts.sort()
        for a, b in zip(cuts[::2], cuts[1::2]):
            for col in range(max(0, int(a)), min(n - 1, int(b)) + 1):
                if a <= col + 0.5 <= b:
                    g[row][col] = True
    return g, sum(sum(r) for r in g) / (n * n)


def ink(g):
    return {(r, c) for r, row in enumerate(g) for c, v in enumerate(row) if v}


def dist_field(g):
    d = {p: 0 for p in ink(g)}
    q = deque(d)
    n = len(g)
    while q:
        r, c = q.popleft()
        for dr in (-1, 0, 1):
            for dc in (-1, 0, 1):
                p = (r + dr, c + dc)
                if 0 <= p[0] < n and 0 <= p[1] < n and p not in d:
                    d[p] = d[(r, c)] + 1
                    q.append(p)
    return d


def iou(a, b):
    x, y = ink(a), ink(b)
    return len(x & y) / max(len(x | y), 1)


# ---------------------------------------------------------------- 主流程 ---


def audit(ky: Path, opencc: Path) -> list[dict]:
    raw = json.loads(GLYPHS_JSON.read_text(encoding="utf-8"))
    glyphs = raw["glyphs"] if isinstance(raw, dict) else raw
    var, rev = seal_chain(ky, opencc)
    font = TTFont(str(SEAL_TTF))
    rows = []
    for g in glyphs:
        hz = g["hanzi"]
        ours, _ = grid(contours_ttf(font, hz))
        cps = cps_for((hz, g.get("traditional"), (g.get("shuowen") or {}).get("headword"),
                       g.get("oracleChar")), var, rev)
        best = None
        for cp in cps:
            p = ky / "svg" / f"u{cp.lower()}.svg"
            if not p.exists() or p.stat().st_size < 100:
                continue
            cs = svg_contours(p)
            if not cs:
                continue
            gr, frac = grid(cs)
            if best is None or frac > best[1]:
                best = (gr, frac, cp)
        row = {"hanzi": hz, "glyph_id": g["id"], "cps": cps,
               "our_ink": round(len(ink(ours)) / (N * N), 3)}
        if not best:
            row.update(cp=None, verdict="no_reference_codepoint")
            rows.append(row)
            continue
        ref, ref_ink, cp = best
        a, b = ink(ours), ink(ref)
        da, db = dist_field(ours), dist_field(ref)
        cov = {r: round(min(sum(1 for p in a if db.get(p, 99) <= r) / max(len(a), 1),
                           sum(1 for p in b if da.get(p, 99) <= r) / max(len(b), 1)), 3) for r in RS}
        best_cov = max(cov.values())
        score = iou(ours, ref)
        row.update(cp=f"U+{int(cp, 16):X}", ref_ink=round(ref_ink, 3), iou=round(score, 3),
                   **{f"cov{r}": v for r, v in cov.items()},
                   verdict=("identical" if score >= 0.90 else
                            "strong" if best_cov >= 0.93 else
                            "ok" if best_cov >= 0.85 else "needs_eyeball"))
        rows.append(row)
    return rows


def sheet(rows, ky: Path, out_dir: Path, per_page=16):
    from PIL import Image, ImageDraw, ImageFont
    font = TTFont(str(SEAL_TTF))
    ui = ImageFont.truetype("/System/Library/Fonts/Hiragino Sans GB.ttc", 17)
    sm = ImageFont.truetype("/System/Library/Fonts/Hiragino Sans GB.ttc", 14)
    cell, lab, cols, pad = 190, 34, 4, 14
    INK, REF, CIN = (26, 24, 22), (58, 88, 132), (176, 60, 44)

    def paint(d, x0, y0, g, fill):
        if not g:
            d.rectangle([x0, y0, x0 + cell, y0 + cell], outline=CIN, width=3)
            d.text((x0 + 34, y0 + cell / 2 - 10), "无参考", font=ui, fill=CIN)
            return
        for i, row in enumerate(g):
            yy = len(g) - 1 - i
            for j, v in enumerate(row):
                if v:
                    d.rectangle([x0 + j * cell / N, y0 + yy * cell / N,
                                 x0 + (j + 1) * cell / N, y0 + (yy + 1) * cell / N], fill=fill)

    pages = (len(rows) + per_page - 1) // per_page
    for pi in range(pages):
        chunk = rows[pi * per_page:(pi + 1) * per_page]
        drows = (len(chunk) + cols - 1) // cols
        img = Image.new("RGB", (cols * (2 * cell + 26 + pad) + pad, drows * (cell + lab + pad) + 70),
                        (255, 255, 255))
        d = ImageDraw.Draw(img)
        d.text((pad, 12), "黑＝我们的 ShuowenSeal.ttf　蓝＝開元小篆该码位 SVG　（每格下方：我们的字 / 码位 / 裁定）",
               font=ui, fill=INK)
        for idx, r in enumerate(chunk):
            x = pad + (idx % cols) * (2 * cell + 26 + pad)
            y = 52 + (idx // cols) * (cell + lab + pad)
            ours, _ = grid(contours_ttf(font, r["hanzi"]))
            ref = None
            if r.get("cp"):
                p = ky / "svg" / f"u{r['cp'][2:].lower()}.svg"
                cs = svg_contours(p) if p.exists() else None
                ref, _ = grid(cs) if cs else (None, 0)
            paint(d, x, y, ours, INK)
            paint(d, x + cell + 14, y, ref, REF)
            d.text((x, y + cell + 4), f"{r['hanzi']}  {r.get('cp') or '（无码位）'}  {r['verdict']}",
                   font=sm, fill=INK if r.get("cp") else CIN)
            d.line([x, y + cell + lab - 6, x + 2 * cell + 14, y + cell + lab - 6], fill=(222, 216, 206))
        f = out_dir / f"bone-seal-vs-kaiyuan-{pi + 1}.png"
        img.save(f)
        print(f"对照图 {pi + 1}/{pages}：", f, f"{img.size[0]}x{img.size[1]}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ky", default="/tmp/ky")
    ap.add_argument("--opencc", default="/tmp")
    ap.add_argument("--sheet", default=str(Path.home() / "Downloads"))
    ap.add_argument("--no-sheet", action="store_true")
    args = ap.parse_args()
    ky, opencc = Path(args.ky), Path(args.opencc)
    if not (ky / "SealSources.txt").exists():
        raise SystemExit(f"缺 {ky}/SealSources.txt —— 先按 docstring 取回 SealSources 与開元小篆 glyphs/ 再跑")

    rows = audit(ky, opencc)
    print("容差 r =", RS, " 栅格", N, " 裁定：", dict(Counter(r["verdict"] for r in rows)),
          f"（{len(rows)} 字）")
    print(f"轮廓逐点一致 iou>=0.90: {sum(1 for r in rows if r.get('iou', 0) >= 0.90)}")
    print(f"容差覆盖 cov>=0.93: {sum(1 for r in rows if max([r[f'cov{x}'] for x in RS if f'cov{x}' in r] or [0]) >= 0.93)}")
    for r in rows:
        if r["verdict"] in ("needs_eyeball", "no_reference_codepoint", "ok"):
            print(f"  {r['verdict']:22} {r['hanzi']} {r.get('cp') or ''} iou={r.get('iou')} "
                  + " ".join(f"cov{x}={r[f'cov{x}']}" for x in RS if f"cov{x}" in r))

    out = Path(args.sheet)
    out.mkdir(parents=True, exist_ok=True)
    jf = out / "seal-shape-audit.json"
    jf.write_text(json.dumps(rows, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("审计 JSON：", jf)
    if not args.no_sheet:
        sheet(rows, ky, out)


main()
