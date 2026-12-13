#!/usr/bin/env python3
"""Minimal App Store Connect API client (stdlib + openssl, no external deps).

Auth: ES256 JWT signed with the ASC API .p8 key. The key is looked up in
~/.appstoreconnect/private_keys, ~/.private_keys, or ~/private_keys.

Usage:
  python3 scripts/asc_api.py GET /apps/6835152760/builds
  python3 scripts/asc_api.py PATCH /appStoreVersions/<id> '{"data":{...}}'

The /v1 prefix is optional: the base URL already carries it, and repeating it
breaks single-resource and POST endpoints.
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = "https://api.appstoreconnect.apple.com/v1"
KEY_ID = os.environ.get("ASC_KEY_ID", "72YZB3ALG2")
ISSUER = os.environ.get(
    "ASC_ISSUER_ID", "9748d1bb-1150-4a41-8580-aeaebb79c4c4"
)


def b64u(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def private_key_path() -> str:
    candidates = [
        os.path.expanduser(f"~/.appstoreconnect/private_keys/AuthKey_{KEY_ID}.p8"),
        os.path.expanduser(f"~/.private_keys/AuthKey_{KEY_ID}.p8"),
        os.path.expanduser(f"~/private_keys/AuthKey_{KEY_ID}.p8"),
    ]
    for path in candidates:
        if os.path.isfile(path):
            return path
    raise SystemExit(f"AuthKey_{KEY_ID}.p8 not found in {candidates}")


def jwt() -> str:
    now = int(time.time())
    header = b64u(json.dumps({"alg": "ES256", "kid": KEY_ID, "typ": "JWT"}).encode())
    payload = b64u(
        json.dumps(
            {
                "iss": ISSUER,
                "iat": now,
                "exp": now + 1200,
                "aud": "appstoreconnect-v1",
            }
        ).encode()
    )
    signing_input = f"{header}.{payload}".encode()
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", private_key_path()],
        input=signing_input,
        capture_output=True,
        check=True,
    ).stdout
    # DER ECDSA signature -> raw r||s (64 bytes), which ASC expects.
    assert der[0] == 0x30 and der[2] == 0x02
    rlen = der[3]
    r = der[4 : 4 + rlen]
    idx = 4 + rlen
    assert der[idx] == 0x02
    slen = der[idx + 1]
    s = der[idx + 2 : idx + 2 + slen]
    r = r.rjust(32, b"\x00")[-32:]
    s = s.rjust(32, b"\x00")[-32:]
    return f"{header}.{payload}.{b64u(r + s)}"


def call(method: str, path: str, body=None):
    if path.startswith("/v1/"):
        path = path[3:]
    url = BASE + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        url,
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {jwt()}",
            "Content-Type": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            raw = response.read().decode()
            code = response.status
    except urllib.error.HTTPError as error:
        raw = error.read().decode()
        code = error.code
    try:
        parsed = json.loads(raw)
    except Exception:
        parsed = raw
    print(f"{method} {path} -> {code}", file=sys.stderr)
    return code, parsed


def main() -> None:
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    method = sys.argv[1].upper()
    path = sys.argv[2]
    body = json.loads(sys.argv[3]) if len(sys.argv) > 3 else None
    _, result = call(method, path, body)
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
