#!/usr/bin/env python3
"""Upload the annotated 6.9" App Store screenshots to App Store Connect.

App Store Connect locks screenshots while a version is "Waiting for Review",
so run this after the review finishes (or after a rejection). It is safe to
re-run: an existing empty APP_IPHONE_67 set is reused, and screenshots that
already exist are skipped.

Usage:
  python3 scripts/upload_screenshots.py \
      --dir ~/Downloads/RealWuhan-AppStore-Screenshots \
      --version 1.0
"""
import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_api  # noqa: E402

APP_ID = "6847166748"
DISPLAY_TYPE = "APP_IPHONE_67"  # 6.7"/6.9": accepts 1290x2796 and 1320x2868


def api(method: str, path: str, body=None):
    code, parsed = asc_api.call(method, path, body)
    if code >= 400:
        raise SystemExit(f"{method} {path} failed ({code}): {json.dumps(parsed)[:500]}")
    return parsed


def upload_file(url: str, headers: list, payload: bytes) -> None:
    req = urllib.request.Request(
        url,
        data=payload,
        method="PUT",
        headers={h["name"]: h["value"] for h in headers},
    )
    with urllib.request.urlopen(req, timeout=120) as response:
        response.read()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", required=True, help="folder with 01-home.png … 06-plan.png")
    parser.add_argument("--version", default="1.0")
    parser.add_argument("--delete-old", action="store_true", help="delete other iPhone screenshot sets")
    parser.add_argument("--replace", action="store_true",
                        help="delete every screenshot in the target set first, so the "
                             "re-uploaded files keep their 01..NN display order")
    args = parser.parse_args()

    files = sorted(
        os.path.join(args.dir, name)
        for name in os.listdir(args.dir)
        if name.lower().endswith(".png")
    )
    if not files:
        raise SystemExit(f"no PNGs in {args.dir}")

    versions = api("GET", f"/apps/{APP_ID}/appStoreVersions?limit=50")["data"]
    version = next((v for v in versions if v["attributes"]["versionString"] == args.version), None)
    if version is None:
        raise SystemExit(f"version {args.version} not found")

    localizations = api(
        "GET", f"/appStoreVersions/{version['id']}/appStoreVersionLocalizations"
    )["data"]
    loc = next((x for x in localizations if x["attributes"]["locale"] == "en-US"), None)
    if loc is None:
        raise SystemExit("en-US localization not found")

    sets = api("GET", f"/appStoreVersionLocalizations/{loc['id']}/appScreenshotSets")["data"]
    target = next(
        (s for s in sets if s["attributes"]["screenshotDisplayType"] == DISPLAY_TYPE), None
    )
    if target is None:
        target = api(
            "POST",
            "/appScreenshotSets",
            {
                "data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": DISPLAY_TYPE},
                    "relationships": {
                        "appStoreVersionLocalization": {
                            "data": {"type": "appStoreVersionLocalizations", "id": loc["id"]}
                        }
                    },
                }
            },
        )["data"]
        print(f"created screenshot set {target['id']}")
    else:
        print(f"reusing screenshot set {target['id']}")

    existing = api("GET", f"/appScreenshotSets/{target['id']}/appScreenshots")["data"]
    if args.replace and existing:
        for s in existing:
            api("DELETE", f"/appScreenshots/{s['id']}")
            print(f"deleted {s['attributes'].get('fileName')}")
        existing = []
    uploaded_names = {s["attributes"].get("fileName") for s in existing}

    for path in files:
        name = os.path.basename(path)
        if name in uploaded_names:
            print(f"skip {name} (already uploaded)")
            continue
        size = os.path.getsize(path)
        shot = api(
            "POST",
            "/appScreenshots",
            {
                "data": {
                    "type": "appScreenshots",
                    "attributes": {"fileName": name, "fileSize": size},
                    "relationships": {
                        "appScreenshotSet": {
                            "data": {"type": "appScreenshotSets", "id": target["id"]}
                        }
                    },
                }
            },
        )["data"]
        with open(path, "rb") as handle:
            payload = handle.read()
        for op in shot["attributes"]["uploadOperations"]:
            offset = op.get("offset", 0)
            length = op.get("length", len(payload) - offset)
            upload_file(op["url"], op.get("requestHeaders", []), payload[offset : offset + length])
        api(
            "PATCH",
            f"/appScreenshots/{shot['id']}",
            {"data": {"type": "appScreenshots", "id": shot["id"], "attributes": {"uploaded": True}}},
        )
        print(f"uploaded {name}")
        time.sleep(0.5)

    if args.delete_old:
        for s in sets:
            if s["id"] == target["id"]:
                continue
            if not s["attributes"]["screenshotDisplayType"].startswith("APP_IPHONE"):
                continue
            api("DELETE", f"/appScreenshotSets/{s['id']}")
            print(f"deleted old set {s['attributes']['screenshotDisplayType']}")


if __name__ == "__main__":
    main()
