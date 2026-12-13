#!/usr/bin/env python3
"""ASC 发版自动化：把「网页点几十次」变成一条命令。

为什么有这个脚本：ASC 网页登录态一两天就掉，每次发版都要用户重新登录 + 2FA，
而建版本页、填多语文案、传截图、提审这套动作本身是完全确定的。
仓库已有 ASC_KEY_ID / ASC_ISSUER_ID / ASC_PRIVATE_KEY 三个密钥（release 与 asc-status 在用），
所以这条路不需要任何人登录。

模式（argv[1] 或 ASC_MODE）：
    selfcheck    只解析 docs/asc/appstore-copy-i18n.md 并打印，不联网（本地可跑）
    inspect      只读：app / 版本 / 本地化 / 截图集 / builds
    prepare      建版本页 + 挂 build + 写全部本地化（商店文案 + What's New）
    screenshots  上传 6.9" 宣传图（APP_IPHONE_67，主语言）
    submit       提交审核
    all          prepare → screenshots → submit

环境变量：
    ASC_KEY_ID / ASC_ISSUER_ID          必填（CI 里来自 secrets）
    ASC_KEY_PATH                        可选，默认按 altool 约定位置找 AuthKey_<id>.p8
    ASC_APP_ID                          可选，默认按 bundleId 查
    ASC_BUNDLE_ID                       默认 com.rocktier.longown
    ASC_VERSION                         默认 1.0
    ASC_BUILD                           默认 1
    ASC_SHOT_DIR                        默认 docs/asc/screenshots/aso-v1
    ASC_PRIMARY_LOCALE                  默认 en-US

只依赖标准库 + openssl。
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_status import _default_key_path, make_token  # noqa: E402

API = "https://api.appstoreconnect.apple.com/v1"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COPY_DOC = os.path.join(ROOT, "docs/asc/appstore-copy-i18n.md")
BASELINE_DOC = os.path.join(ROOT, "docs/asc/appstore-copy.md")

VERSION = os.environ.get("ASC_VERSION", "1.0")
BUILD = os.environ.get("ASC_BUILD", "1")
PRIMARY = os.environ.get("ASC_PRIMARY_LOCALE", "en-US")
SHOT_DIR = os.environ.get("ASC_SHOT_DIR", "docs/asc/screenshots/aso-v1")
# 1320×2868 是 6.9 寸尺寸；ASC API 的枚举里 6.9 与 6.7 合并在 APP_IPHONE_67，
# 旧枚举 APP_IPHONE_69 已在 2026-12 前后被移除，故按顺序试。
SHOT_TYPES = [t.strip() for t in os.environ.get("ASC_SHOT_TYPE", "APP_IPHONE_67,APP_IPHONE_69").split(",") if t.strip()]
BUNDLE_ID = os.environ.get("ASC_BUNDLE_ID", "com.rocktier.longown")
SUPPORT_URL = os.environ.get("ASC_SUPPORT_URL", "https://www.rocktier.com")
PRIVACY_URL = os.environ.get("ASC_PRIVACY_URL", "https://www.rocktier.com/privacy/longown")
COPYRIGHT = os.environ.get("ASC_COPYRIGHT", "© 2026 Rocktier")

# 文档里写 de / ar，ASC 的 locale 代码是 de-DE / ar-SA
LOCALE_ALIAS = {"de": "de-DE", "en": "en-US", "fr": "fr-FR", "pt": "pt-BR", "es": "es-ES", "ar": "ar-SA"}

TARGET_LOCALES = [
    "en-US",
    "zh-Hans",
    "zh-Hant",
    "ja",
    "ko",
    "de-DE",
    "es-ES",
    "es-MX",
    "pt-BR",
    "fr-FR",
    "ar-SA",
]


# ---------------------------------------------------------------- 文档解析


def _section(text: str, heading: str) -> str:
    """取 '## heading' 到下一个 '## ' 之间的内容。"""
    pattern = rf"^## {re.escape(heading)}[^\n]*\n(.*?)(?=^## |\Z)"
    found = re.search(pattern, text, re.M | re.S)
    return found.group(1) if found else ""


def _table(text: str, heading: str) -> dict[str, str]:
    """解析 '| locale | 文案 |' 表；跳过「见 xxx」这类指路值。"""
    values: dict[str, str] = {}
    for line in _section(text, heading).splitlines():
        if not line.startswith("| ") or line.startswith("| locale") or set(line) <= set("|- :"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2:
            continue
        label = cells[0].replace("（基线）", "").replace("(baseline)", "").strip()
        value = cells[1].strip().strip("`").strip()
        if not value or value.startswith("见 "):
            continue
        for name in _locale_names(label):
            values[name] = value
    return values


def _locale_names(label: str) -> list[str]:
    """'es-ES / es-MX（同一份）' → ['es-ES', 'es-MX']；'de' → ['de-DE']。"""
    label = re.sub(r"[（(].*?[）)]", "", label)
    names = []
    for part in re.split(r"\s*/\s*", label):
        part = part.strip()
        if not part:
            continue
        names.append(LOCALE_ALIAS.get(part, part))
    return names


def _fenced_blocks(text: str, heading: str) -> dict[str, str]:
    """解析 '### locale' + ``` 代码块 的多语段落。"""
    values: dict[str, str] = {}
    body = _section(text, heading)
    pattern = re.compile(r"^### ([^\n]+)\n(.*?)(?=^### |\Z)", re.M | re.S)
    for found in pattern.finditer(body):
        label = found.group(1).strip()
        block = re.search(r"```\n(.*?)```", found.group(2), re.S)
        if not block:
            continue
        content = block.group(1).strip("\n").rstrip()
        for name in _locale_names(label):
            values[name] = content
    return values


def parse_baseline() -> dict[str, str]:
    """英文基线（description / keywords）不在多语表里，只在 appstore-copy.md。"""
    if not os.path.isfile(BASELINE_DOC):
        return {}
    text = open(BASELINE_DOC, encoding="utf-8").read()
    out: dict[str, str] = {}
    block = re.search(r"^## Description[^\n]*\n(.*?)(?=^## )", text, re.M | re.S)
    if block:
        fenced = re.search(r"```\n(.*?)```", block.group(1), re.S)
        if fenced:
            out["description"] = fenced.group(1).strip("\n").rstrip()
    block = re.search(r"^## Keywords[^\n]*\n(.*?)(?=^## )", text, re.M | re.S)
    if block:
        fenced = re.search(r"```\n(.*?)```", block.group(1), re.S)
        if fenced:
            out["keywords"] = fenced.group(1).strip()
    return out


def parse_copy() -> dict[str, dict[str, str]]:
    text = open(COPY_DOC, encoding="utf-8").read()
    names: dict[str, str] = {}
    for heading in ("App Name", "Subtitle"):
        for locale, value in _table(text, heading).items():
            names.setdefault(locale, {})[heading] = value
    promo = _table(text, "Promotional Text")
    keywords = _table(text, "Keywords")
    description = _fenced_blocks(text, "Description")
    whatsnew = _fenced_blocks(text, "What's New — " + VERSION)
    baseline = parse_baseline()

    payload: dict[str, dict[str, str]] = {}
    for locale in TARGET_LOCALES:
        entry: dict[str, str] = {}
        if locale in description:
            entry["description"] = description[locale]
        if locale in keywords:
            entry["keywords"] = keywords[locale]
        if locale in promo:
            entry["promotionalText"] = promo[locale]
        if locale in whatsnew:
            entry["whatsNew"] = whatsnew[locale]
        if locale == PRIMARY:
            for field, value in baseline.items():
                entry.setdefault(field, value)
        payload[locale] = entry

    # 文档里没写的语种（例如线上的 pl 槽位）用英文兜底，避免商店列表回退成空白
    primary_entry = payload[PRIMARY]
    for locale in TARGET_LOCALES:
        for field, value in primary_entry.items():
            payload[locale].setdefault(field, value)
    return {"version_fields": payload, "app_fields": names}


def selfcheck() -> int:
    parsed = parse_copy()
    app_fields = parsed["app_fields"]
    version_fields = parsed["version_fields"]
    print(f"=== App Name / Subtitle（{len(app_fields)} 语）===")
    for locale in TARGET_LOCALES:
        row = app_fields.get(locale, {})
        print(f"  {locale:9s} name={row.get('App Name', '—')!r} subtitle={row.get('Subtitle', '—')!r}")
    print(f"\n=== 版本字段（{VERSION}）===")
    missing: list[str] = []
    for locale in TARGET_LOCALES:
        row = version_fields.get(locale, {})
        marks = {
            "description": len(row.get("description", "")),
            "keywords": len(row.get("keywords", "")),
            "promo": len(row.get("promotionalText", "")),
            "whatsnew": len(row.get("whatsNew", "")),
        }
        gaps = [k for k, v in marks.items() if not v]
        line = "  ".join(f"{k}={v}" for k, v in marks.items())
        print(f"  {locale:9s} {line}{'  ← 缺 ' + ','.join(gaps) if gaps else ''}")
        if gaps:
            missing.append(f"{locale}:{','.join(gaps)}")
    print("\n缺失：", ", ".join(missing) if missing else "无")
    return 0 if not missing else 1


# ---------------------------------------------------------------- HTTP


class ASC:
    def __init__(self) -> None:
        key_id = os.environ.get("ASC_KEY_ID")
        issuer_id = os.environ.get("ASC_ISSUER_ID")
        if not key_id or not issuer_id:
            raise SystemExit("需要 ASC_KEY_ID 与 ASC_ISSUER_ID 环境变量")
        key_path = os.environ.get("ASC_KEY_PATH") or _default_key_path(key_id)
        if not key_path or not os.path.isfile(key_path):
            raise SystemExit(f"找不到私钥 AuthKey_{key_id}.p8")
        self.token = make_token(key_id, issuer_id, key_path)

    def request(self, method: str, path: str, body: dict | None = None, raw: bytes | None = None,
                headers: dict | None = None, quiet: bool = False, soft: bool = False) -> dict:
        url = path if path.startswith("http") else f"{API}{path}"
        data = None
        all_headers = {"Authorization": f"Bearer {self.token}"}
        if body is not None:
            data = json.dumps(body).encode()
            all_headers["Content-Type"] = "application/json"
        elif raw is not None:
            data = raw
        if headers:
            all_headers.update(headers)
        request = urllib.request.Request(url, data=data, headers=all_headers, method=method)
        try:
            with urllib.request.urlopen(request, timeout=120) as response:
                payload = response.read()
                return json.loads(payload) if payload else {}
        except urllib.error.HTTPError as error:
            detail = error.read().decode("utf-8", "replace")
            if soft:
                if not quiet:
                    print(f"[soft {error.code}] {method} {path[:100]}\n{detail[:400]}")
                return {}
            if not quiet:
                print(f"[HTTP {error.code}] {method} {path[:120]}")
                print(detail[:1500])
            raise SystemExit(f"ASC 请求失败：{method} {path[:80]} → {error.code}") from error

    def upload_put(self, url: str, chunk: bytes, headers: dict) -> None:
        """分片上传：只带 uploadOperations 给的 header。

        关键坑：不能附 Authorization。苹果的对象存储对多余 header 直接 400 Invalid request，
        而且这里的 URL 是预签名地址，不需要 JWT。
        """
        request = urllib.request.Request(url, data=chunk, headers=headers, method="PUT")
        try:
            with urllib.request.urlopen(request, timeout=180) as response:
                response.read()
        except urllib.error.HTTPError as error:
            detail = error.read().decode("utf-8", "replace")
            print(f"[HTTP {error.code}] PUT {url[:90]}\n{detail[:600]}")
            raise SystemExit(f"分片上传失败 → {error.code}") from error

    def get(self, path: str, quiet: bool = False) -> dict:
        return self.request("GET", path, quiet=quiet)

    def pages(self, path: str, limit: int = 200) -> list[dict]:
        sep = "&" if "?" in path else "?"
        out: list[dict] = []
        cursor = f"{path}{sep}limit={limit}"
        while cursor:
            page = self.get(cursor)
            out.extend(page.get("data", []))
            cursor = page.get("links", {}).get("next")
        return out


# ---------------------------------------------------------------- 主流程


def resolve_app(api: ASC) -> str:
    app_id = os.environ.get("ASC_APP_ID")
    if app_id:
        return app_id
    quoted = urllib.parse.quote(BUNDLE_ID)
    apps = api.get(f"/apps?filter[bundleId]={quoted}").get("data", [])
    if not apps:
        raise SystemExit(f"ASC 里没有 bundle id 为 {BUNDLE_ID} 的 App")
    return apps[0]["id"]


def find_build(api: ASC, app_id: str) -> dict:
    query = urllib.parse.urlencode({"filter[app]": app_id, "filter[version]": BUILD,
                                    "filter[expired]": "false", "limit": 10})
    rows = api.get(f"/builds?{query}").get("data", [])
    rows.sort(key=lambda r: r["attributes"].get("uploadedDate") or "", reverse=True)
    ready = [r for r in rows if r["attributes"].get("processingState") == "VALID"]
    if not ready:
        states = [(r["id"], r["attributes"].get("processingState")) for r in rows]
        raise SystemExit(f"没有可用的 build {BUILD}（找到 {states}）")
    return ready[0]


def list_versions(api: ASC, app_id: str) -> list[dict]:
    return api.get(f"/apps/{app_id}/appStoreVersions?limit=20&filter[platform]=IOS").get("data", [])


def pick_version(api: ASC, app_id: str, version_string: str) -> dict | None:
    for row in list_versions(api, app_id):
        if row["attributes"].get("versionString") == version_string:
            return row
    return None


def previous_version(api: ASC, app_id: str) -> dict | None:
    """线上版本（READY_FOR_DISTRIBUTION）优先，否则取 createdDate 最新且非本版本的。"""
    rows = [r for r in list_versions(api, app_id) if r["attributes"].get("versionString") != VERSION]
    online = [r for r in rows if r["attributes"].get("appStoreState") == "READY_FOR_DISTRIBUTION"]
    pool = online or rows
    pool.sort(key=lambda r: r["attributes"].get("createdDate") or "", reverse=True)
    return pool[0] if pool else None


def localizations(api: ASC, version_id: str) -> dict[str, dict]:
    rows = api.get(f"/appStoreVersions/{version_id}/appStoreVersionLocalizations?limit=50").get("data", [])
    return {r["attributes"]["locale"]: r for r in rows}


EDITABLE_STATES = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "REJECTED",
    "METADATA_REJECTED",
    "INVALID_BINARY",
}


def cmd_inspect(api: ASC) -> int:
    app_id = resolve_app(api)
    app = api.get(f"/apps/{app_id}").get("data", {})
    print(f"APP {app_id} {app.get('attributes', {}).get('name')} ({BUNDLE_ID})")

    print("\n=== 版本 ===")
    versions = list_versions(api, app_id)
    for row in versions:
        a = row.get("attributes", {})
        print(f"  {row['id']}  {a.get('versionString')} | {a.get('appStoreState')}"
              f" | releaseType={a.get('releaseType')} | created={a.get('createdDate')}")

    print("\n=== builds ===")
    query = urllib.parse.urlencode({"filter[app]": app_id, "limit": 6})
    for row in api.get(f"/builds?{query}").get("data", []):
        a = row.get("attributes", {})
        print(f"  {row['id']}  build {a.get('version')} | {a.get('processingState')}"
              f" | expired={a.get('expired')} | uploaded={a.get('uploadedDate')}")

    target = pick_version(api, app_id, VERSION)
    base = previous_version(api, app_id)
    for label, version in (("基线", base), (VERSION, target)):
        if not version:
            print(f"\n=== {label} 版本：无 ===")
            continue
        print(f"\n=== {label} 版本 {version['attributes'].get('versionString')} 本地化 ===")
        for locale, row in sorted(localizations(api, version["id"]).items()):
            a = row["attributes"]
            print(f"  {locale:9s} id={row['id']}"
                  f" desc={len(a.get('description') or '')}"
                  f" kw={len(a.get('keywords') or '')}"
                  f" promo={len(a.get('promotionalText') or '')}"
                  f" whatsnew={len(a.get('whatsNew') or '')}"
                  f" support={a.get('supportUrl')}")

    if target:
        print(f"\n=== {VERSION} 截图集 ===")
        for locale, row in sorted(localizations(api, target["id"]).items()):
            sets = api.get(f"/appStoreVersionLocalizations/{row['id']}/appScreenshotSets?limit=20").get("data", [])
            if not sets:
                continue
            detail = []
            for item in sets:
                shots = api.get(f"/appScreenshotSets/{item['id']}/appScreenshots?limit=20").get("data", [])
                detail.append(f"{item['attributes'].get('screenshotDisplayType')}×{len(shots)}")
            print(f"  {locale:9s} {'  '.join(detail)}")

    print("\n=== appInfos ===")
    infos = api.get(f"/apps/{app_id}/appInfos?limit=10").get("data", [])
    for info in infos:
        print(f"  {info['id']} state={info['attributes'].get('appStoreState')}")
        rows = api.get(f"/appInfos/{info['id']}/appInfoLocalizations?limit=50").get("data", [])
        for row in sorted(rows, key=lambda r: r["attributes"]["locale"]):
            a = row["attributes"]
            print(f"    {a['locale']:9s} name={a.get('name')!r} subtitle={a.get('subtitle')!r}")
    return 0


def ensure_version(api: ASC, app_id: str) -> dict:
    version = pick_version(api, app_id, VERSION)
    build = find_build(api, app_id)
    if version:
        state = version["attributes"].get("appStoreState")
        print(f"复用已有 {VERSION} 版本 {version['id']}（{state}）")
        if state in EDITABLE_STATES:
            api.request("PATCH", f"/appStoreVersions/{version['id']}",
                        {"data": {"type": "appStoreVersions", "id": version["id"],
                                  "attributes": {"releaseType": "AFTER_APPROVAL"}}})
        return version

    base = previous_version(api, app_id)
    attributes: dict = {"platform": "IOS", "versionString": VERSION, "releaseType": "AFTER_APPROVAL",
                        "copyright": COPYRIGHT}
    if base and base["attributes"].get("copyright"):
        attributes["copyright"] = base["attributes"]["copyright"]
    body = {
        "data": {
            "type": "appStoreVersions",
            "attributes": attributes,
            "relationships": {
                "app": {"data": {"type": "apps", "id": app_id}},
                "build": {"data": {"type": "builds", "id": build["id"]}},
            },
        }
    }
    created = api.request("POST", "/appStoreVersions", body).get("data", {})
    print(f"已创建 {VERSION} 版本 {created.get('id')}，挂 build {BUILD}（{build['id']}）")
    return created


def base_value(base_loc: dict | None, field: str, fallback: str | None) -> str | None:
    if base_loc:
        value = base_loc.get("attributes", {}).get(field)
        if value:
            return value
    return fallback


def cmd_prepare(api: ASC) -> int:
    app_id = resolve_app(api)
    parsed = parse_copy()
    version_fields = parsed["version_fields"]
    app_fields = parsed["app_fields"]

    version = ensure_version(api, app_id)
    version_id = version["id"]

    base = previous_version(api, app_id)
    base_locs = localizations(api, base["id"]) if base else {}
    primary_base = base_locs.get(PRIMARY, {})
    existing = localizations(api, version_id)

    problems: list[str] = []
    for locale in TARGET_LOCALES:
        row = version_fields.get(locale, {})
        reference = base_locs.get(locale, primary_base)
        attributes = {
            "description": row.get("description") or base_value(reference, "description", None),
            "keywords": row.get("keywords") or base_value(reference, "keywords", None),
            "promotionalText": row.get("promotionalText")
            or base_value(reference, "promotionalText", None),
            "whatsNew": row.get("whatsNew"),
            "supportUrl": base_value(reference, "supportUrl", SUPPORT_URL),
            "marketingUrl": base_value(reference, "marketingUrl", SUPPORT_URL),
        }
        attributes = {k: v for k, v in attributes.items() if v}
        missing = [k for k in ("description", "keywords", "whatsNew", "supportUrl") if k not in attributes]
        if missing:
            problems.append(f"{locale} 缺 {','.join(missing)}")
            continue

        if locale in existing:
            body = {"data": {"type": "appStoreVersionLocalizations", "id": existing[locale]["id"],
                             "attributes": attributes}}
            try:
                api.request("PATCH", f"/appStoreVersionLocalizations/{existing[locale]['id']}", body)
                print(f"  更新本地化 {locale}")
            except SystemExit as error:
                problems.append(f"{locale}: {error}")
        else:
            body = {"data": {"type": "appStoreVersionLocalizations",
                             "attributes": {"locale": locale, **attributes},
                             "relationships": {"appStoreVersion": {
                                 "data": {"type": "appStoreVersions", "id": version_id}}}}}
            try:
                api.request("POST", "/appStoreVersionLocalizations", body)
                print(f"  新建本地化 {locale}")
            except SystemExit as error:
                problems.append(f"{locale}: {error}")

    # App 名 / 副标题 属于 appInfo 层，只补新增语种
    if app_fields:
        info = None
        for _ in range(10):
            infos = api.get(f"/apps/{app_id}/appInfos?limit=10").get("data", [])
            editable = [i for i in infos if i["attributes"].get("appStoreState") == "PREPARE_FOR_SUBMISSION"]
            info = (editable or infos or [None])[0]
            if editable:
                break
            time.sleep(6)
        if info is None:
            problems.append("找不到 appInfo")
        else:
            print(f"\nappInfo {info['id']} state={info['attributes'].get('appStoreState')}")
            try:
                api.request("PATCH", f"/appInfos/{info['id']}", {
                    "data": {"type": "appInfos", "id": info["id"],
                             "relationships": {"primaryCategory": {
                                 "data": {"type": "appCategories", "id": "PRODUCTIVITY"}}}}})
                print("  primaryCategory = PRODUCTIVITY")
            except SystemExit as error:
                problems.append(f"primaryCategory: {error}")
            rows = api.get(f"/appInfos/{info['id']}/appInfoLocalizations?limit=50").get("data", [])
            present = {r["attributes"]["locale"]: r for r in rows}
            for locale in TARGET_LOCALES:
                fields = app_fields.get(locale, {})
                attributes = {k: v for k, v in (("name", fields.get("App Name")),
                                                ("subtitle", fields.get("Subtitle"))) if v}
                if locale == PRIMARY:
                    attributes["privacyPolicyUrl"] = PRIVACY_URL
                if not attributes:
                    continue
                try:
                    if locale in present:
                        current = present[locale]["attributes"]
                        if all(current.get(k) == v for k, v in attributes.items()):
                            continue
                        api.request("PATCH", f"/appInfoLocalizations/{present[locale]['id']}",
                                    {"data": {"type": "appInfoLocalizations",
                                              "id": present[locale]["id"], "attributes": attributes}})
                        print(f"  更新 appInfo {locale}: {attributes}")
                    else:
                        api.request("POST", "/appInfoLocalizations",
                                    {"data": {"type": "appInfoLocalizations",
                                              "attributes": {"locale": locale, **attributes},
                                              "relationships": {"appInfo": {
                                                  "data": {"type": "appInfos", "id": info["id"]}}}}})
                        print(f"  新建 appInfo {locale}: {attributes}")
                except SystemExit as error:
                    problems.append(f"appInfo {locale}: {error}")

    if problems:
        print("\n未写入的语种：", "; ".join(problems))
        return 1
    print(f"\n本地化完成：{len(TARGET_LOCALES)} 语")
    return 0


def shot_files() -> list[str]:
    directory = SHOT_DIR if os.path.isabs(SHOT_DIR) else os.path.join(ROOT, SHOT_DIR)
    files = sorted(f for f in os.listdir(directory) if f.lower().endswith(".png"))
    if not files:
        raise SystemExit(f"{directory} 里没有 PNG")
    return [os.path.join(directory, f) for f in files]


def cmd_screenshots(api: ASC, app_id: str | None = None) -> int:
    app_id = app_id or resolve_app(api)
    version = pick_version(api, app_id, VERSION)
    if not version:
        raise SystemExit(f"还没有 {VERSION} 版本页，先跑 prepare")
    locs = localizations(api, version["id"])
    if PRIMARY not in locs:
        raise SystemExit(f"{VERSION} 版本没有 {PRIMARY} 本地化")
    loc_id = locs[PRIMARY]["id"]

    sets = api.get(f"/appStoreVersionLocalizations/{loc_id}/appScreenshotSets?limit=20").get("data", [])
    target = next((s for s in sets if s["attributes"].get("screenshotDisplayType") in SHOT_TYPES), None)
    if target:
        existing = api.get(f"/appScreenshotSets/{target['id']}/appScreenshots?limit=20").get("data", [])
        if existing:
            print(f"已有 {len(existing)} 张 6.9\" 图，先清空再传")
            for shot in existing:
                api.request("DELETE", f"/appScreenshots/{shot['id']}")
        api.request("DELETE", f"/appScreenshotSets/{target['id']}")
        print("旧截图集已删除")

    created_set = {}
    for display_type in SHOT_TYPES:
        created_set = api.request("POST", "/appScreenshotSets", {
            "data": {"type": "appScreenshotSets",
                     "attributes": {"screenshotDisplayType": display_type},
                     "relationships": {"appStoreVersionLocalization": {
                         "data": {"type": "appStoreVersionLocalizations", "id": loc_id}}}}
        }, soft=True).get("data") or {}
        if created_set:
            print(f"截图集 {created_set['id']}（{display_type}）")
            break
    if not created_set:
        raise SystemExit(f"创建截图集失败：{SHOT_TYPES} 全部不可用")
    set_id = created_set["id"]

    pending: list[tuple[str, str]] = []  # (screenshot id, 文件名)
    for path in shot_files():
        data = open(path, "rb").read()
        name = os.path.basename(path)
        reserved = api.request("POST", "/appScreenshots", {
            "data": {"type": "appScreenshots",
                     "attributes": {"fileName": name, "fileSize": len(data)},
                     "relationships": {"appScreenshotSet": {
                         "data": {"type": "appScreenshotSets", "id": set_id}}}}
        }).get("data", {})
        shot_id = reserved["id"]
        operations = reserved["attributes"].get("uploadOperations") or []
        for op in operations:
            chunk = data[op["offset"]: op["offset"] + op["length"]]
            api.upload_put(op["url"], chunk, {h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        api.request("PATCH", f"/appScreenshots/{shot_id}", {
            "data": {"type": "appScreenshots", "id": shot_id,
                     "attributes": {"uploaded": True,
                                    "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        pending.append((shot_id, name))
        print(f"  上传 {name}（{len(data) // 1024} KB，{len(operations)} 个分片）")

    deadline = time.time() + 600
    while time.time() < deadline:
        states = []
        for shot_id, name in pending:
            state = api.get(f"/appScreenshots/{shot_id}", quiet=True)["data"]["attributes"].get("assetDeliveryState", {})
            states.append((name, state.get("state")))
        states_str = ", ".join(f"{n}={s}" for n, s in states)
        if all(s == "COMPLETE" for _, s in states):
            print(f"\n{len(pending)} 张全部 COMPLETE")
            return 0
        if any(s == "FAILED" for _, s in states):
            print(f"处理失败：{states_str}")
            return 1
        print(f"  处理中… {states_str}")
        time.sleep(15)
    print("等待截图处理超时")
    return 1


def ensure_review_detail(api: ASC, version: dict, base: dict | None) -> None:
    """审核备注（App Review Information）是挂在版本上的，新版本页是空的，缺了会拒绝提交。"""
    detail = api.get(f"/appStoreVersions/{version['id']}/appStoreReviewDetail", quiet=True).get("data")
    if detail:
        print("审核备注已存在")
        return
    if not base:
        print("没有可参照的旧版本，跳过审核备注")
        return
    source = api.get(f"/appStoreVersions/{base['id']}/appStoreReviewDetail", quiet=True).get("data")
    if not source:
        print("旧版本也没有审核备注，跳过")
        return
    attrs = {k: v for k, v in source["attributes"].items()
             if k in {"contactFirstName", "contactLastName", "contactPhone", "contactEmail",
                      "demoAccountName", "demoAccountPassword", "demoAccountRequired", "notes"}}
    api.request("POST", "/appStoreReviewDetails", {
        "data": {"type": "appStoreReviewDetails", "attributes": attrs,
                 "relationships": {"appStoreVersion": {
                     "data": {"type": "appStoreVersions", "id": version["id"]}}}}})
    print(f"已从 {base['attributes'].get('versionString')} 复制审核备注")


def cmd_submit(api: ASC) -> int:
    app_id = resolve_app(api)
    version = pick_version(api, app_id, VERSION)
    if not version:
        raise SystemExit(f"还没有 {VERSION} 版本页")
    state = version["attributes"].get("appStoreState")
    if state == "WAITING_FOR_REVIEW":
        print(f"{VERSION} 已在 WAITING_FOR_REVIEW，无需重复提交")
        return 0
    if state not in EDITABLE_STATES:
        raise SystemExit(f"{VERSION} 当前状态 {state}，不提交")

    build = find_build(api, app_id)
    api.request("PATCH", f"/appStoreVersions/{version['id']}", {
        "data": {"type": "appStoreVersions", "id": version["id"],
                 "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
    print(f"已挂 build {BUILD}")

    ensure_review_detail(api, version, previous_version(api, app_id))

    submissions = api.get(f"/apps/{app_id}/reviewSubmissions?limit=10").get("data", [])
    open_sub = next((s for s in submissions
                     if s["attributes"].get("state") in {"READY_FOR_SUBMISSION", "IN_REVIEW"}), None)
    if open_sub and open_sub["attributes"].get("state") == "IN_REVIEW":
        print("已有 IN_REVIEW 的提交单，退出")
        return 0
    if open_sub:
        sub_id = open_sub["id"]
        print(f"复用提交单 {sub_id}")
    else:
        sub = api.request("POST", "/reviewSubmissions", {
            "data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                     "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}
        }).get("data", {})
        sub_id = sub["id"]
        print(f"新建提交单 {sub_id}")

    items = api.get(f"/reviewSubmissions/{sub_id}/items?limit=20").get("data", [])
    if not any(i["relationships"]["appStoreVersion"]["data"]["id"] == version["id"]
               for i in items if "appStoreVersion" in i.get("relationships", {})):
        api.request("POST", "/reviewSubmissionItems", {
            "data": {"type": "reviewSubmissionItems",
                     "relationships": {
                         "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                         "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version["id"]}}}}
        })
        print(f"已把 {VERSION} 加入提交单")

    api.request("PATCH", f"/reviewSubmissions/{sub_id}", {
        "data": {"type": "reviewSubmissions", "id": sub_id, "attributes": {"submitted": True}}})
    print(f"{VERSION} 已提交审核")
    return 0


def main() -> int:
    mode = (sys.argv[1] if len(sys.argv) > 1 else os.environ.get("ASC_MODE", "inspect")).strip()
    if mode == "selfcheck":
        return selfcheck()

    api = ASC()
    if mode == "inspect":
        return cmd_inspect(api)
    if mode == "prepare":
        return cmd_prepare(api)
    if mode == "screenshots":
        return cmd_screenshots(api)
    if mode == "submit":
        return cmd_submit(api)
    if mode == "all":
        code = cmd_prepare(api)
        if code:
            return code
        code = cmd_screenshots(api)
        if code:
            return code
        return cmd_submit(api)
    raise SystemExit(f"未知模式 {mode}")


if __name__ == "__main__":
    raise SystemExit(main())
