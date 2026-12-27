#!/usr/bin/env python3
"""清理 CI 每次打包新建的孤儿开发证书。

为什么需要：release.yml 跑在全新 runner 上，keychain 里没有对应私钥，
Xcode 的自动签名 + ASC API key 就会新建一张 displayName 为
`Created via API` 的 DEVELOPMENT 证书。Apple 对每账号这类证书有配额上限，
连着发几个版本就会占满，下一次 archive 直接失败在签名环节。

清理口径（宁可少删，不可错删）：
- 只删 `certificateType` 为 `DEVELOPMENT` 且 `displayName` **精确等于**
  `Created via API` 的证书。
- displayName 是姓名的个人证书一律不碰；`DISTRIBUTION` / `DEVELOPER_ID_*`
  / `MAC_INSTALLER_*` 一律不碰。
- 默认 dry-run，必须显式 `--apply` 才真的删。
- `--keep N` 保留最近创建的 N 张（默认 0：全删，让本次 archive 重新建一张）。

用法：
    ASC_KEY_ID=... ASC_ISSUER_ID=... python3 .github/scripts/prune_api_dev_certs.py
    ASC_KEY_ID=... ASC_ISSUER_ID=... python3 .github/scripts/prune_api_dev_certs.py --apply

私钥查找与鉴权复用同目录的 asc_status.py，不重复实现 JWT。
"""

from __future__ import annotations

import argparse
import os
import sys
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from asc_status import API, _default_key_path, get, make_token  # noqa: E402

# 只有这一类会被清理。见文件头「清理口径」。
PRUNABLE_TYPE = "DEVELOPMENT"
PRUNABLE_NAME = "Created via API"


def delete(path: str, token: str) -> int:
    request = urllib.request.Request(
        f"{API}{path}",
        method="DELETE",
        headers={"Authorization": f"Bearer {token}"},
    )
    try:
        with urllib.request.urlopen(request, timeout=45) as response:
            return response.status
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "replace")[:400]
        raise SystemExit(f"HTTP {error.code} on DELETE {path}\n{detail}") from error


def recency_key(attributes: dict) -> str:
    """越新越大。证书 API 不保证有 createdDate，用到期日兜底（开发证一年期）。"""
    return attributes.get("createdDate") or attributes.get("expirationDate") or ""


def main() -> int:
    parser = argparse.ArgumentParser(description="清理 Created via API 的孤儿开发证书")
    parser.add_argument("--apply", action="store_true", help="真的删除；不加只做 dry-run")
    parser.add_argument("--keep", type=int, default=0, help="保留最近创建的 N 张（默认 0）")
    args = parser.parse_args()

    key_id = os.environ.get("ASC_KEY_ID")
    issuer_id = os.environ.get("ASC_ISSUER_ID")
    if not key_id or not issuer_id:
        sys.stderr.write("需要 ASC_KEY_ID 与 ASC_ISSUER_ID 环境变量\n")
        return 2

    key_path = os.environ.get("ASC_KEY_PATH") or _default_key_path(key_id)
    if not key_path or not os.path.isfile(key_path):
        sys.stderr.write(f"找不到私钥 AuthKey_{key_id}.p8\n")
        return 2

    token = make_token(key_id, issuer_id, key_path)
    certificates = get("/certificates?limit=200", token).get("data", [])

    prunable = [
        cert
        for cert in certificates
        if cert.get("attributes", {}).get("certificateType") == PRUNABLE_TYPE
        and cert.get("attributes", {}).get("displayName") == PRUNABLE_NAME
    ]
    prunable.sort(key=lambda cert: recency_key(cert.get("attributes", {})), reverse=True)

    print(f"=== 证书总览（{len(certificates)} 张）===")
    for cert in certificates:
        attributes = cert.get("attributes", {})
        print(
            f"  {cert.get('id')} | {attributes.get('certificateType')}"
            f" | {attributes.get('displayName')} | exp={attributes.get('expirationDate')}"
        )

    keep = max(0, args.keep)
    victims = prunable[keep:]
    print(
        f"\n=== 可清理（{PRUNABLE_TYPE} / {PRUNABLE_NAME}）{len(prunable)} 张，"
        f"保留 {min(keep, len(prunable))} 张，计划删除 {len(victims)} 张 ==="
    )
    for cert in victims:
        attributes = cert.get("attributes", {})
        print(f"  - {cert.get('id')} | exp={attributes.get('expirationDate')}")

    if not victims:
        print("没有需要清理的证书。")
        return 0

    if not args.apply:
        print("\n[dry-run] 未删除。加 --apply 才真删。")
        return 0

    for cert in victims:
        status = delete(f"/certificates/{cert.get('id')}", token)
        print(f"  已删除 {cert.get('id')} → HTTP {status}")

    remaining = get("/certificates?limit=200", token).get("data", [])
    left = [
        cert
        for cert in remaining
        if cert.get("attributes", {}).get("certificateType") == PRUNABLE_TYPE
        and cert.get("attributes", {}).get("displayName") == PRUNABLE_NAME
    ]
    print(f"\n清理后仍有 {len(left)} 张 {PRUNABLE_NAME} 的 {PRUNABLE_TYPE} 证书。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
