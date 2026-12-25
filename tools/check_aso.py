#!/usr/bin/env python3
"""ASO copy validator for Rocktier iOS store listings.

Usage:
    python3 tools/check_aso.py FILE [FILE ...]
    python3 tools/check_aso.py --all

Parses markdown copy docs:
  - multi-locale table docs (`| locale | `text` |` tables per field)
  - single-locale fenced-block docs (RealWuhan listing.md / appstore-copy.md)

Hard rules (errors):
  App Name <= 30, Subtitle <= 30, Keywords <= 100, Promotional Text <= 170
  Keywords: no ", " (space after comma), no empty terms, no duplicate terms
  (exact, plural, or substring-overlap with Name/Subtitle words), no stop words,
  no third-party trademark words
  Copy: no trial-day claims (store redline: never promise free trial days)
"""
from __future__ import annotations

import argparse
import glob
import os
import re
import sys
import unicodedata

LIMITS = {"name": 30, "subtitle": 30, "keywords": 100, "promo": 170}
FIELD_LABELS = {
    "name": "Name",
    "subtitle": "Subtitle",
    "keywords": "Keywords",
    "promo": "Promo",
}

STOP_WORDS = {
    "a", "an", "the", "and", "or", "of", "for", "to", "in", "on", "with", "at",
    "by", "from", "is", "are", "be", "as", "it", "its", "your", "you", "my",
    "me", "we", "our", "this", "that", "these", "those", "free", "best", "app",
    "apps", "new", "pro", "plus", "top", "no", "not", "so", "very", "all",
}

TRADEMARKS = {
    "chatgpt", "openai", "gpt", "claude", "anthropic", "cursor", "notion",
    "obsidian", "copilot", "gemini", "markitdown", "pandoc", "mineru",
    "iphone", "ipad", "apple", "google", "microsoft", "android", "reddit",
}

TRIAL_RE = re.compile(
    r"(\b\d+[\s-]?day\s+(free\s+)?trial\b"
    r"|\d+\s*天\s*(免费|免費)?\s*试用"
    r"|\d+\s*天\s*(免费|免費)?\s*試用"
    r"|\d+\s*日間?\s*(の)?\s*無料"
    r"|\d+\s*일\s*(무료|체험)"
    r"|\d+\s*(días?|dias?)\s+de\s+prueba\s+gratis"
    r"|\d+\s*jours?\s+d'essai\s+gratuit)",
    re.IGNORECASE,
)


def normalize_heading(raw: str) -> str:
    h = raw.strip().lower()
    h = re.split(r"[（(]", h)[0].strip()
    h = h.replace("**", "").strip()
    return h


def field_of(heading: str):
    h = normalize_heading(heading)
    h = h.replace("_", " ")
    if "what" in h or "change" in h or "description" in h or "url" in h:
        return None
    if h in ("app name", "name", "title"):
        return "name"
    if h == "subtitle":
        return "subtitle"
    if h == "keywords":
        return "keywords"
    if h in ("promotional text", "promotional", "promo"):
        return "promo"
    return None


def strip_backticks(cell: str):
    m = re.search(r"`([^`]+)`", cell)
    return m.group(1).strip() if m else None


def singular(token: str) -> str:
    t = token.casefold()
    if len(t) > 3 and t.endswith("s") and not t.endswith("ss"):
        return t[:-1]
    return t


def latin_tokens(text: str):
    return [t for t in re.findall(r"[a-z0-9]+", unicodedata.normalize("NFKD", text).casefold()) if t]


def parse_sections(text: str):
    """Yield (heading, body_lines)."""
    cur = None
    buf = []
    for line in text.splitlines():
        if line.startswith("## "):
            if cur is not None:
                yield cur, buf
            cur = line[3:].strip()
            buf = []
        elif cur is not None:
            buf.append(line)
    if cur is not None:
        yield cur, buf


def parse_table_rows(lines):
    rows = []
    for line in lines:
        s = line.strip()
        if not s.startswith("|"):
            continue
        cells = [c.strip() for c in s.strip("|").split("|")]
        if len(cells) < 2:
            continue
        loc = cells[0].strip().strip("`")
        if loc.lower() in ("locale", "language", "") or set(loc) <= set("-: "):
            continue
        ref_m = re.search(r"见\s*`([^`]+)`", cells[1])
        if ref_m:
            value, ref = None, ref_m.group(1)
        else:
            value, ref = strip_backticks(cells[1]), None
        rows.append((loc, value, ref, s))
    return rows


def parse_fenced(lines):
    blocks = []
    in_block = False
    cur = []
    for line in lines:
        if line.strip().startswith("```"):
            if in_block:
                blocks.append("\n".join(cur).strip("\n"))
                cur = []
                in_block = False
            else:
                in_block = True
            continue
        if in_block:
            cur.append(line)
    return blocks


def clean_locale(loc: str) -> str:
    loc = re.sub(r"[（(].*", "", loc).strip()
    return loc or "en-US"


def load_doc(path: str):
    """Return {locale: {field: (value, where)}}."""
    text = open(path, encoding="utf-8").read()
    data: dict[str, dict[str, tuple[str, str]]] = {}
    for heading, lines in parse_sections(text):
        field = field_of(heading)
        if field is None:
            continue
        rows = parse_table_rows(lines)
        if rows:
            for loc, value, ref, _raw in rows:
                loc = clean_locale(loc)
                if value is None and ref:
                    # resolve "见 `other.md`"
                    other = os.path.join(os.path.dirname(path), ref)
                    if os.path.exists(other):
                        other_data = load_doc(other)
                        v = other_data.get(loc, {}).get(field, other_data.get("en-US", {}).get(field))
                        if v:
                            value = v[0]
                if value is None:
                    continue
                data.setdefault(loc, {})[field] = (value, f"{path}:{heading}")
        else:
            blocks = parse_fenced(lines)
            if blocks:
                data.setdefault("en-US", {})[field] = (blocks[0], f"{path}:{heading}")
    return data


def lens(text: str) -> int:
    return len(text)


def validate_locale(loc: str, fields: dict[str, tuple[str, str]]):
    errs = []
    warn = []
    info = {}
    name = fields.get("name", ("", ""))[0]
    sub = fields.get("subtitle", ("", ""))[0]
    kw = fields.get("keywords", ("", ""))[0]
    promo = fields.get("promo", ("", ""))[0]
    for field, value in (("name", name), ("subtitle", sub), ("keywords", kw), ("promo", promo)):
        if not value and field in ("name", "subtitle", "keywords"):
            warn.append(f"missing {FIELD_LABELS[field]}")
        if value and lens(value) > LIMITS[field]:
            errs.append(f"{FIELD_LABELS[field]} {lens(value)}/{LIMITS[field]} over limit")
    info["lengths"] = {f: lens(v) for f, v in (("name", name), ("subtitle", sub), ("keywords", kw), ("promo", promo))}

    if kw:
        if ", " in kw:
            errs.append("Keywords contain comma+space")
        if kw != kw.strip():
            errs.append("Keywords have leading/trailing whitespace")
        terms = kw.split(",")
        if any(t == "" for t in terms):
            errs.append("Keywords contain empty term (leading/trailing/double comma)")
        seen = {}
        for t in terms:
            raw = t
            t_norm = t.strip().casefold()
            if not t_norm:
                continue
            if not raw.strip() == raw:
                errs.append(f"Keywords term '{raw}' has stray whitespace")
            if t_norm in seen:
                errs.append(f"duplicate keyword '{raw}'")
            seen[t_norm] = raw
            if t_norm != t_norm.strip():
                errs.append(f"keyword '{raw}' padded")
        # plural duplicates within keywords
        sing = {}
        for t_norm, raw in seen.items():
            key = singular(t_norm)
            if key in sing and sing[key] != t_norm:
                errs.append(f"plural-duplicate keywords '{sing[key]}' / '{t_norm}'")
            sing.setdefault(key, t_norm)
        # stop words (single-word english terms)
        for t_norm in seen:
            if t_norm in STOP_WORDS:
                errs.append(f"stop word in keywords: '{t_norm}'")
        # trademarks
        for t_norm in seen:
            for tok in re.findall(r"[a-z0-9]+", t_norm):
                if tok in TRADEMARKS:
                    errs.append(f"third-party trademark '{tok}' in keyword '{t_norm}'")
            if any(ch.isalpha() and ord(ch) > 127 for ch in t_norm):
                continue
        # cross-field duplicates with name + subtitle
        ns = f"{name} {sub}"
        ns_tokens = set()
        for tok in latin_tokens(ns):
            ns_tokens.add(tok)
            ns_tokens.add(singular(tok))
        ns_norm = unicodedata.normalize("NFKC", ns).casefold()
        ns_compact = re.sub(r"\s+", "", ns_norm)
        for t_norm, raw in seen.items():
            has_non_ascii = any(ord(c) > 127 for c in t_norm)
            if has_non_ascii:
                compact = re.sub(r"\s+", "", unicodedata.normalize("NFKC", t_norm))
                toks = [x for x in re.split(r"[\s,，、/·|]+", unicodedata.normalize("NFKC", t_norm)) if x]
                # a CJK/cjk-kana term that appears verbatim in name/subtitle is a dup
                if compact and compact in ns_compact:
                    errs.append(f"keyword '{raw}' duplicates Name/Subtitle text")
                elif len(toks) > 1:
                    for tok in toks:
                        if len(tok) >= 2 and re.sub(r"\s+", "", tok) in ns_compact:
                            errs.append(f"keyword term '{tok}' (in '{raw}') duplicates Name/Subtitle")
            else:
                for tok in re.findall(r"[a-z0-9]+", t_norm):
                    if tok in ns_tokens or singular(tok) in ns_tokens:
                        errs.append(f"keyword '{raw}' duplicates Name/Subtitle word '{tok}'")

    for field, value in (("promo", promo),):
        if value and TRIAL_RE.search(value):
            errs.append(f"{FIELD_LABELS[field]} promises trial days")

    return errs, warn, info


def discover() -> list[str]:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pats = [
        os.path.join(root, "*", "docs", "asc", "appstore-copy*.md"),
        os.path.join(root, "*", "docs", "app-store", "listing.md"),
        os.path.join(root, "*", "docs", "asc", "listing*.md"),
    ]
    files = []
    for p in pats:
        files.extend(glob.glob(p))
    # skip i18n copy inside old release checklists; only listing/copy docs
    return sorted(set(files))


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="*")
    ap.add_argument("--all", action="store_true")
    args = ap.parse_args(argv)
    files = args.files
    if args.all or not files:
        files = discover()
    if not files:
        print("no ASO copy docs found", file=sys.stderr)
        return 2
    total_errs = 0
    for path in files:
        if not os.path.exists(path):
            print(f"missing file: {path}", file=sys.stderr)
            total_errs += 1
            continue
        data = load_doc(path)
        rel = os.path.relpath(path, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        if not data:
            print(f"{rel}: no ASO fields parsed")
            continue
        for loc in sorted(data):
            errs, warns, info = validate_locale(loc, data[loc])
            l = info["lengths"]
            status = "PASS" if not errs else "FAIL"
            print(
                f"{rel} [{loc}] {status}  "
                f"name={l['name']}/30 sub={l['subtitle']}/30 kw={l['keywords']}/100 promo={l['promo']}/170"
            )
            for w in warns:
                print(f"  ! {w}")
            for e in errs:
                print(f"  x {e}")
            total_errs += len(errs)
    print(f"\n{len(files)} file(s), {total_errs} error(s)")
    return 1 if total_errs else 0


if __name__ == "__main__":
    sys.exit(main())
