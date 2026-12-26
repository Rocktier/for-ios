#!/usr/bin/env python3
"""把 `Resources/Localizable.xcstrings` 摊平成各语言的 `.lproj/Localizable.strings`。

## 为什么不用 Xcode 直接编译字符串目录

CI run `47597488027` 实测：`LocalizableCoverageTests.testSimplifiedChineseTakesEffectAtRuntime`
运行时拿到的仍是英文原文（`String(localized: "Start", locale: zh-Hans)` 返回 "Start"）。
根因不在测试，在打包：xcodegen 生成的工程 `knownRegions` 只有 `(Base, en)`，
`.xcstrings` 被当作普通资源处理，App bundle 里没有 `zh-Hans.lproj`，运行时就只能回落到英文。

而 xcodegen 只会为**普通目录下的 `.lproj`** 生成 `PBXVariantGroup` 并把语言写进
`knownRegions`（实测：给 `.lproj` 目录本身建 source 只会得到 folder reference，
连 Resources 阶段都进不去）。

所以这里分工：
- `Resources/Localizable.xcstrings` —— **唯一可编辑源**，中英对照、diff 干净；
- `Localizations/<lang>.lproj/Localizable.strings` —— **构建输入**，本脚本生成，不要手改；
- target 只依赖 `Localizations`，`knownRegions` 才会真的带上 zh-Hans / zh-Hant。

CI 用 `--check` 跑一遍：生成结果与磁盘不一致就失败，防止有人改了 xcstrings 忘记同步。

用法：
    python3 scripts/sync_localizations.py           # 生成/更新
    python3 scripts/sync_localizations.py --check   # 只校验，CI 用
"""

from __future__ import annotations

import argparse
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "Resources", "Localizable.xcstrings")
OUTPUT_ROOT = os.path.join(ROOT, "Localizations")

HEADER = (
    "/* 由 scripts/sync_localizations.py 从 Resources/Localizable.xcstrings 生成。\n"
    "   不要手改这个文件：改源目录后重新跑脚本。 */\n\n"
)


def escape(text: str) -> str:
    out = text.replace("\\", "\\\\").replace('"', '\\"')
    out = out.replace("\r\n", "\n").replace("\n", "\\n").replace("\t", "\\t")
    return out


def load_catalog() -> dict:
    with open(CATALOG, encoding="utf-8") as handle:
        catalog = json.load(handle)
    if catalog.get("sourceLanguage") != "en":
        sys.exit(f"源语言必须是 en，实际是 {catalog.get('sourceLanguage')!r}")
    return catalog


def render_language(catalog: dict, language: str) -> str:
    """返回某个语言的 .strings 全文。语言 = en 时直接取 key 本身（基准语言不变）。"""
    lines = [HEADER]
    for key in sorted(catalog["strings"]):
        entry = catalog["strings"][key]
        if language == "en":
            value = key
        else:
            unit = ((entry.get("localizations") or {}).get(language) or {}).get("stringUnit") or {}
            value = unit.get("value")
            if value is None:
                # 缺这条就不写：让覆盖率测试在运行时暴露，而不是静默生成空串
                continue
        lines.append(f'"{escape(key)}" = "{escape(value)}";\n')
    return "".join(lines)


def languages(catalog: dict) -> list[str]:
    found = {"en"}
    for entry in catalog["strings"].values():
        found.update((entry.get("localizations") or {}).keys())
    return sorted(found)


def main() -> int:
    parser = argparse.ArgumentParser(description="xcstrings → .lproj/Localizable.strings")
    parser.add_argument("--check", action="store_true", help="只校验磁盘产物是否与源一致")
    args = parser.parse_args()

    catalog = load_catalog()
    languages_found = languages(catalog)
    problems: list[str] = []
    written: list[str] = []

    for language in languages_found:
        content = render_language(catalog, language)
        path = os.path.join(OUTPUT_ROOT, f"{language}.lproj", "Localizable.strings")
        if args.check:
            if not os.path.isfile(path):
                problems.append(f"缺文件：{os.path.relpath(path, ROOT)}")
                continue
            with open(path, encoding="utf-8") as handle:
                if handle.read() != content:
                    problems.append(f"与源不一致：{os.path.relpath(path, ROOT)}")
        else:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as handle:
                handle.write(content)
            written.append(os.path.relpath(path, ROOT))

    if args.check:
        if problems:
            print("本地化产物与 Localizable.xcstrings 不一致：")
            for problem in problems:
                print(f"  - {problem}")
            print("\n跑 `python3 scripts/sync_localizations.py` 重新生成后提交。")
            return 1
        print(f"本地化产物一致（{len(languages_found)} 种语言，{len(catalog['strings'])} 条词条）。")
        return 0

    for path in written:
        print(f"写出 {path}")
    print(f"共 {len(languages_found)} 种语言 / {len(catalog['strings'])} 条词条。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
