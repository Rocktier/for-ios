#!/usr/bin/env python3
"""查 App Store Connect 的版本 / 构建 / 内购状态（只读）。

为什么有这个脚本：ASC 网页端登录态一两天就掉，查一次审核结果要重新登录 + 2FA。
走 ASC API 只需要仓库/本机已有的 .p8 私钥，不需要任何人登录。

用法：
    ASC_KEY_ID=XXXXXXXXXX \
    ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx \
    python3 scripts/asc_status.py

私钥按 ~/.appstoreconnect/private_keys / ~/.private_keys / ~/private_keys 顺序找
AuthKey_<ASC_KEY_ID>.p8（前两个是 xcrun altool 的约定位置），可用 ASC_KEY_PATH 覆盖。
bundle id 默认 com.rocktier.boneandink，可用 ASC_BUNDLE_ID 覆盖。

只用标准库 + openssl（macOS 与 ubuntu runner 都自带）。
"""

from __future__ import annotations

import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"


def b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def _read_der_length(der: bytes, i: int) -> tuple[int, int]:
    length = der[i]
    i += 1
    if length & 0x80:
        count = length & 0x7F
        length = int.from_bytes(der[i : i + count], "big")
        i += count
    return length, i


def der_signature_to_raw(der: bytes) -> bytes:
    """ECDSA-Sig-Value (SEQUENCE of two INTEGERs) -> JOSE 的 raw R||S，各 32 字节。"""
    i = 0
    if der[i] != 0x30:
        raise ValueError("not a DER sequence")
    i += 1
    _, i = _read_der_length(der, i)

    parts = []
    for name in ("r", "s"):
        if der[i] != 0x02:
            raise ValueError(f"missing INTEGER for {name}")
        i += 1
        size, i = _read_der_length(der, i)
        parts.append(int.from_bytes(der[i : i + size], "big"))
        i += size

    return b"".join(value.to_bytes(32, "big") for value in parts)


def make_token(key_id: str, issuer_id: str, key_path: str) -> str:
    now = int(time.time())
    head = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
    body = b64(
        json.dumps(
            {"iss": issuer_id, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
            separators=(",", ":"),
        ).encode()
    )
    signing_input = f"{head}.{body}".encode()

    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing_input,
        capture_output=True,
        check=True,
    ).stdout

    return f"{head}.{body}.{b64(der_signature_to_raw(der))}"


KEY_DIRS = (
    "~/.appstoreconnect/private_keys",
    "~/.private_keys",
    "~/private_keys",
)


def _default_key_path(key_id: str) -> str | None:
    for directory in KEY_DIRS:
        candidate = os.path.expanduser(f"{directory}/AuthKey_{key_id}.p8")
        if os.path.isfile(candidate):
            return candidate
    return None


def get(path: str, token: str) -> dict:
    request = urllib.request.Request(f"{API}{path}", headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(request, timeout=45) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")[:400]
        raise SystemExit(f"HTTP {error.code} on {path}\n{detail}") from error


def main() -> int:
    key_id = os.environ.get("ASC_KEY_ID")
    issuer_id = os.environ.get("ASC_ISSUER_ID")
    if not key_id or not issuer_id:
        return int(bool(sys.stderr.write("需要 ASC_KEY_ID 与 ASC_ISSUER_ID 环境变量\n"))) or 2

    key_path = os.environ.get("ASC_KEY_PATH") or _default_key_path(key_id)
    if not key_path or not os.path.isfile(key_path):
        sys.stderr.write(
            f"找不到私钥 AuthKey_{key_id}.p8，试过：ASC_KEY_PATH、"
            "~/.appstoreconnect/private_keys、~/.private_keys、~/private_keys\n"
        )
        return 2

    bundle_id = os.environ.get("ASC_BUNDLE_ID", "com.rocktier.boneandink")
    token = make_token(key_id, issuer_id, key_path)

    apps = get(f"/apps?filter[bundleId]={urllib.parse.quote(bundle_id)}", token).get("data", [])
    if not apps:
        sys.stderr.write(f"ASC 里没有 bundle id 为 {bundle_id} 的 App\n")
        return 1
    app = apps[0]
    app_id = app["id"]
    print(f"APP {app_id} {app['attributes'].get('name')} ({bundle_id})")

    print("\n=== 版本 ===")
    for row in get(f"/apps/{app_id}/appStoreVersions?limit=10", token).get("data", []):
        a = row.get("attributes", {})
        print(
            f"  {a.get('versionString')} | {a.get('platform')} | {a.get('appStoreState')}"
            f" | releaseType={a.get('releaseType')} | created={a.get('createdDate')}"
        )

    print("\n=== 构建 ===")
    for row in get(f"/apps/{app_id}/builds?limit=5", token).get("data", []):
        a = row.get("attributes", {})
        print(
            f"  build {a.get('version')} | {a.get('processingState')}"
            f" | uploaded={a.get('uploadedDate')} | expired={a.get('expired')}"
        )

    print("\n=== 内购 ===")
    for row in get(f"/apps/{app_id}/inAppPurchasesV2?limit=10", token).get("data", []):
        a = row.get("attributes", {})
        print(
            f"  {a.get('productId')} | {a.get('inAppPurchaseType')} | {a.get('state')}"
            f" | familyShareable={a.get('familyShareable')}"
        )

    print("\n=== 证书 ===")
    for row in get("/certificates?limit=50", token).get("data", []):
        a = row.get("attributes", {})
        print(
            f"  {row.get('id')} | {a.get('certificateType')} | {a.get('displayName')}"
            f" | serial={a.get('serialNumber')} | exp={a.get('expirationDate')}"
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
