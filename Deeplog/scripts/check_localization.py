#!/usr/bin/env python3
"""本地化自检（可在无 Xcode 的机器上跑）。

三件事：
1. 目录本身的硬约束：sourceLanguage=en、每个 key 都有 zh-Hans/zh-Hant 且 state=translated、
   译文非空且不等于 key（专有名词白名单除外）、占位符的多重集合与 key 完全一致。
2. 目录里的 key 在源码里确实用得到（在支持的 API 里出现过）——抓「key 拼错/改文案后忘了回填」。
3. 源码里看起来要翻译的字面量，是否都进了目录——抓漏翻。

退出码：1 = 有硬错误（1、2 的失配算硬错误）；漏翻只打警告，因为单位、纯数字、用户数据
本来就不该进目录。
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
from collections import Counter

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "Resources" / "Localizable.xcstrings"

SOURCES = sorted(
    list((ROOT / "Sources").rglob("*.swift"))
    + list((ROOT / "Packages").rglob("*.swift"))
)
# 测试代码里也有字面量，但它们不是 UI 文案
SKIP_DIRS = ("Tests", "UITests")

PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|f|\.\df)")
# 允许「译文 == 原文」的专有名词
SAME_AS_KEY_OK = {"Deeplog", "Deeplog Pro", "iCloud Sync", "CSV export", "CSV 导出", "CSV 匯出", "md4ai", "Longown", "Bone & Ink"}

# 取字面量作为 key 的 API（SwiftUI / Foundation / AppIntents）
CALL_SITES = (
    r"(?:Text|Button|Label|Section|Menu|TextField|Toggle|SharePreview)\("
    r"|\.navigationTitle\(|\.alert\(|\.confirmationDialog\(|\.accessibilityLabel\(Text\("
    r"|String\(localized:|LocalizedStringKey\(|IntentDescription\(|\.description\("
)

INTERP = re.compile(r"\\\((?:[^()]|\([^()]*\))*\)")
INT_HINT = re.compile(
    r"\bInt\(|\.count\b|\bminutes\b|\bdays\b|\bwindow\b|\bdaysLeft\b|plannedMinutes"
    r"|historyDays|activeDays|skippedRows|completed|interrupted\b"
)


def placeholders(text: str) -> Counter:
    return Counter(PLACEHOLDER.findall(text))


def bucket(spec: str) -> tuple[int | None, str]:
    """%(2$)?lld -> (2, 'lld')；无位置参数算 None（按出现顺序）。"""
    body = spec[1:]
    pos = None
    if "$" in body:
        head, body = body.split("$", 1)
        pos = int(head)
    return pos, body


def normalize(specs: list[str]) -> Counter:
    """把占位符归一成「位置无关」的类型多重集合，用于跨语序比较。"""
    counts: Counter = Counter()
    implicit = 0
    for spec in specs:
        pos, kind = bucket(spec)
        if pos is None:
            implicit += 1
            counts[kind] += 1
        else:
            counts[kind] += 1
    return counts


def mixed_positional(specs: list[str]) -> bool:
    """同一个串里位置参数与隐式参数混用 —— CFString 会错位，属于硬错误。"""
    has_pos = any("$" in s for s in specs)
    has_implicit = any("$" not in s for s in specs)
    return has_pos and has_implicit


ESCAPES = {"n": "\n", "t": "\t", '"': '"', "\\": "\\", "0": "\0", "'": "'"}


def unescape(raw: str) -> str:
    out, i = [], 0
    while i < len(raw):
        if raw[i] == "\\" and i + 1 < len(raw) and raw[i + 1] in ESCAPES:
            out.append(ESCAPES[raw[i + 1]])
            i += 2
            continue
        out.append(raw[i])
        i += 1
    return "".join(out)


def normalize_multiline(raw: str) -> str:
    """按 Swift 规则还原多行串：去掉紧跟起始引号的空行、按结束引号缩进裁剪每行前缀。"""
    lines = raw.split("\n")
    if lines and lines[0].strip() == "":
        lines = lines[1:]
    indent = ""
    if lines and lines[-1].strip() == "":
        indent = lines[-1]
        lines = lines[:-1]
    trimmed = []
    for ln in lines:
        trimmed.append(ln[len(indent) :] if indent and ln.startswith(indent) else ln)
    out = ""
    for idx, ln in enumerate(trimmed):
        last = idx == len(trimmed) - 1
        if not last and ln.endswith("\\"):
            out += ln[:-1]          # 行尾反斜杠续行：吃掉反斜杠与换行
        elif last:
            out += ln
        else:
            out += ln + "\n"
    return out


def scan_strings(path: pathlib.Path):
    """逐字扫一个 .swift 文件，产出 (行号, 字面量, 是否在多行串里)。

    只做「够用」的解析：识别 // 与 /* */ 注释、转义、反斜杠括号插值（含括号嵌套）、
    三引号多行串（含行尾反斜杠续行）。插值原样保留，交给 key_regex 匹配。
    """
    text = path.read_text(encoding="utf-8")
    i, n, line = 0, len(text), 1
    in_line_comment = in_block_comment = False
    while i < n:
        ch = text[i]
        if ch == "\n":
            line += 1
            i += 1
            in_line_comment = False
            continue
        if in_line_comment:
            i += 1
            continue
        if in_block_comment:
            if text.startswith("*/", i):
                in_block_comment = False
                i += 2
            else:
                i += 1
            continue
        if text.startswith("//", i):
            in_line_comment = True
            i += 2
            continue
        if text.startswith("/*", i):
            in_block_comment = True
            i += 2
            continue
        if text.startswith('"""', i):
            start_line, i = line, i + 3
            buf = []
            while i < n and not text.startswith('"""', i):
                if text[i] == "\n":
                    line += 1
                buf.append(text[i])
                i += 1
            i += 3
            yield start_line, unescape(normalize_multiline("".join(buf))), True
            continue
        if ch == '"':
            start_line, i = line, i + 1
            buf, depth = [], 0
            while i < n:
                c = text[i]
                if c == "\\" and i + 1 < n:
                    if text[i + 1] == "(":
                        depth += 1
                        buf.append("\\(")
                        i += 2
                        continue
                    buf.append(text[i : i + 2])
                    i += 2
                    continue
                if depth:
                    depth += (c == "(") - (c == ")")
                    buf.append(c)
                    i += 1
                    continue
                if c == '"':
                    i += 1
                    break
                buf.append(c)
                i += 1
            yield start_line, unescape("".join(buf)), False
            continue
        i += 1


def literals_in_source():
    found, call_sites = [], []
    for path in SOURCES:
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        rel = str(path.relative_to(ROOT))
        for lineno, lit, _multi in scan_strings(path):
            found.append((rel, lineno, lit))
    return found


def call_site_literals():
    """只挑「作为 key 传给本地化 API」的位置：这些位置的字面量本该进目录。"""
    found = []
    for path in SOURCES:
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        rel = str(path.relative_to(ROOT))
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.strip().startswith("//"):
                continue
            for m in re.finditer(CALL_SITES, line):
                rest = line[m.end() :]
                if rest[:3] == '"""' or rest.lstrip()[:1] == '"':
                    found.append((rel, lineno, rest.lstrip()[:1]))
    return found


def key_regex(key: str) -> re.Pattern:
    """把 key 里的占位符变成通配，用来匹配「源码里同一个句子」。"""
    parts, last = [], 0
    for m in PLACEHOLDER.finditer(key):
        parts.append(re.escape(key[last : m.start()]))
        parts.append(r"\\\(.+?\)")
        last = m.end()
    parts.append(re.escape(key[last:]))
    return re.compile("".join(parts))


def main() -> int:
    raw = CATALOG.read_text(encoding="utf-8")
    catalog = json.loads(raw)
    errors: list[str] = []
    warnings: list[str] = []

    if catalog.get("sourceLanguage") != "en":
        errors.append(f"sourceLanguage 必须是 en，实际是 {catalog.get('sourceLanguage')!r}")
    strings = catalog.get("strings", {})
    if len(strings) <= 80:
        errors.append(f"key 只有 {len(strings)} 条（<=80），像是没做完")

    langs = ("zh-Hans", "zh-Hant")
    for key, entry in strings.items():
        locs = entry.get("localizations", {})
        key_specs = PLACEHOLDER.findall(key)
        if mixed_positional(key_specs):
            errors.append(f"[{key}] 英文 key 里位置参数与隐式参数混用")
        for lang in langs:
            unit = locs.get(lang, {}).get("stringUnit", {})
            value = unit.get("value", "")
            if unit.get("state") != "translated":
                errors.append(f"[{key}] {lang} state={unit.get('state')!r}")
            if not value.strip():
                errors.append(f"[{key}] {lang} 译文为空")
                continue
            if value == key and key not in SAME_AS_KEY_OK:
                errors.append(f"[{key}] {lang} 译文与 key 相同（漏翻）")
            specs = PLACEHOLDER.findall(value)
            if mixed_positional(specs):
                errors.append(f"[{key}] {lang} 译文里位置参数与隐式参数混用")
            if normalize(specs) != normalize(key_specs):
                errors.append(
                    f"[{key}] {lang} 占位符不一致：key={key_specs} 译文={specs}"
                )

    lits = literals_in_source()
    hits_by_key = {key: 0 for key in strings}
    regexes = {key: key_regex(key) for key in strings}
    for _, _, lit in lits:
        for key, rx in regexes.items():
            if rx.fullmatch(lit):
                hits_by_key[key] += 1

    for key, hits in hits_by_key.items():
        if hits == 0:
            errors.append(f"[{key}] 目录里有、源码里找不到对应字面量（key 拼错或文案已改）")
    for _rel, _lineno, _ in call_site_literals():
        pass
    for rel, lineno, lit in lits:
        if INTERP.search(lit) or not re.search(r"[A-Za-z]{3}", lit):
            continue  # 纯插值 / 纯数字单位（"h"、"@" 等）不要求进目录
        if not any(rx.fullmatch(lit) for rx in regexes.values()):
            warnings.append(f"{rel}:{lineno} 未进目录：{lit!r}")

    print(f"catalog: {CATALOG.relative_to(ROOT)}")
    print(f"keys: {len(strings)}（zh-Hans {sum(1 for v in strings.values() if 'zh-Hans' in v.get('localizations', {}))} 条 / "
          f"zh-Hant {sum(1 for v in strings.values() if 'zh-Hant' in v.get('localizations', {}))} 条）")
    print(f"源码里被引用的 key: {sum(1 for n in hits_by_key.values() if n)}/{len(strings)}")
    for w in warnings:
        print("WARN:", w)
    for e in errors:
        print("ERROR:", e)
    print("RESULT:", "FAIL" if errors else "PASS")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
