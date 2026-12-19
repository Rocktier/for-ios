#!/usr/bin/env python3
"""Wait for the just-uploaded TestFlight build to process, then attach it to an internal beta group.

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_APP_ID, ASC_BUILD_NUMBER,
     ASC_KEY_PATH (default ~/private_keys/AuthKey_<id>.p8),
     ASC_GROUP_ID (optional; skip attach if empty),
     ASC_POLL_TIMEOUT (seconds, default 1800).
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
        length = int.from_bytes(der[i:i + count], "big")
        i += count
    return length, i


def der_to_raw(der: bytes) -> bytes:
    i = 0
    if der[i] != 0x30:
        raise ValueError("not a DER sequence")
    i += 1
    _, i = _read_der_length(der, i)
    parts = []
    for _ in range(2):
        if der[i] != 0x02:
            raise ValueError("missing INTEGER")
        i += 1
        size, i = _read_der_length(der, i)
        parts.append(int.from_bytes(der[i:i + size], "big"))
        i += size
    return b"".join(v.to_bytes(32, "big") for v in parts)


def make_token(key_id: str, issuer_id: str, key_path: str) -> str:
    now = int(time.time())
    head = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
    body = b64(json.dumps(
        {"iss": issuer_id, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
        separators=(",", ":"),
    ).encode())
    signing = f"{head}.{body}".encode()
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout
    return f"{head}.{body}.{b64(der_to_raw(der))}"


class ASC:
    def __init__(self, key_id: str, issuer_id: str, key_path: str):
        self.key_id = key_id
        self.issuer_id = issuer_id
        self.key_path = key_path
        self.token = make_token(key_id, issuer_id, key_path)

    def request(self, method: str, path: str, payload=None):
        # Refresh the JWT each call; ASC processing can outlast the 15-minute token.
        self.token = make_token(self.key_id, self.issuer_id, self.key_path)
        data = json.dumps(payload).encode() if payload is not None else None
        req = urllib.request.Request(
            API + path, data=data, method=method,
            headers={"Authorization": f"Bearer {self.token}", "Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read().decode()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as err:
            detail = err.read().decode()
            raise RuntimeError(f"{method} {path} -> HTTP {err.code}: {detail}") from None


def main() -> int:
    key_id = os.environ["ASC_KEY_ID"]
    issuer_id = os.environ["ASC_ISSUER_ID"]
    app_id = os.environ["ASC_APP_ID"]
    build_number = os.environ["ASC_BUILD_NUMBER"]
    group_id = os.environ.get("ASC_GROUP_ID", "").strip()
    key_path = os.environ.get("ASC_KEY_PATH") or os.path.expanduser(f"~/private_keys/AuthKey_{key_id}.p8")
    timeout = int(os.environ.get("ASC_POLL_TIMEOUT", "1800"))
    api = ASC(key_id, issuer_id, key_path)

    deadline = time.time() + timeout
    build_id = None
    while time.time() < deadline:
        query = urllib.parse.urlencode({
            "filter[app]": app_id, "filter[version]": build_number,
            "sort": "-uploadedDate", "limit": "10",
        })
        rows = api.request("GET", f"/builds?{query}").get("data", [])
        for row in rows:
            attrs = row.get("attributes", {})
            if str(attrs.get("version")) != str(build_number):
                continue
            state = attrs.get("processingState")
            print(f"build {build_number} state={state} id={row['id']}", flush=True)
            if state == "VALID":
                build_id = row["id"]
                break
            if state in {"INVALID", "FAILED"}:
                raise SystemExit(f"build {build_number} processing failed: {state}")
        if build_id:
            break
        time.sleep(20)

    if not build_id:
        raise SystemExit(f"timed out waiting for build {build_number} to become VALID")

    if group_id:
        try:
            group = api.request("GET", f"/betaGroups/{group_id}")["data"]["attributes"]
        except RuntimeError as err:
            print(f"group {group_id} unreadable: {err}", flush=True)
            group = None
        if group and group.get("hasAccessToAllBuilds"):
            print(f"group {group_id} is an internal all-builds group; build {build_number} is already visible")
            return 0
        last_err = None
        for attempt in range(6):
            try:
                api.request("POST", f"/betaGroups/{group_id}/relationships/builds",
                            {"data": [{"type": "builds", "id": build_id}]})
                print(f"attached build {build_number} to group {group_id}")
                last_err = None
                break
            except RuntimeError as err:
                last_err = err
                msg = str(err).lower()
                if "already" in msg or "409" in msg:
                    print(f"group attach skipped/already present: {err}")
                    last_err = None
                    break
                # ASC can briefly return 404 for a freshly VALID build; retry.
                print(f"attach retry {attempt + 1}/6: {str(err)[:120]}", flush=True)
                time.sleep(15)
        if last_err is not None:
            raise last_err
    else:
        print("no group id supplied; internal all-builds group picks it up automatically")
    return 0


if __name__ == "__main__":
    sys.exit(main())
