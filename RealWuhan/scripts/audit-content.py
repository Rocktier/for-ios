#!/usr/bin/env python3
"""Read-only integrity audit for the bundled RealWuhan content package.

Usage:
    python3 scripts/audit-content.py [content-dir]

Exit code 0 when no errors; 1 when broken links, out-of-bbox coordinates or
missing image files are found. Warnings (e.g. metro stations without
coordinates) do not fail the run.
"""

from __future__ import annotations

import json
import os
import sys

LAT_RANGE = (30.35, 30.85)
LON_RANGE = (113.95, 114.60)


def load(root: str, name: str):
    with open(os.path.join(root, name), encoding="utf-8") as handle:
        return json.load(handle)


def image_paths(blocks) -> list[str]:
    found: list[str] = []

    def walk(node):
        if isinstance(node, dict):
            if node.get("type") == "image":
                path = node.get("path") or node.get("src")
                if path:
                    found.append(path)
            for value in node.values():
                walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(blocks)
    return found


def main() -> int:
    root = sys.argv[1] if len(sys.argv) > 1 else "content/v2026.08.08"
    articles = load(root, "articles.json")["items"]
    places = load(root, "places.json")["items"]
    metro = load(root, "metro.json")

    errors: list[str] = []
    warnings: list[str] = []

    slugs = {a.get("slug") for a in articles if a.get("slug")}
    for place in places:
        name = place.get("name") or place.get("id")
        post = place.get("post")
        if post and post not in slugs:
            errors.append(f"place {name!r} points to missing article slug {post!r}")

        coord = place.get("coordinate") or {}
        lat, lon = coord.get("latitude"), coord.get("longitude")
        if lat is None or lon is None:
            errors.append(f"place {name!r} has no coordinate")
        elif not (LAT_RANGE[0] < lat < LAT_RANGE[1] and LON_RANGE[0] < lon < LON_RANGE[1]):
            errors.append(f"place {name!r} coordinate outside Wuhan bbox: {lat}, {lon}")

        media = place.get("media") or {}
        cover = media.get("coverImage") if isinstance(media, dict) else None
        if cover:
            path = cover if not cover.startswith("content/") else cover
            if not os.path.exists(os.path.join(root, path)):
                errors.append(f"place {name!r} cover image missing: {cover}")

    article_dir = os.path.join(root, "articles")
    for filename in sorted(os.listdir(article_dir)):
        if not filename.endswith(".json"):
            continue
        with open(os.path.join(article_dir, filename), encoding="utf-8") as handle:
            article = json.load(handle)
        for path in image_paths(article.get("blocks") or article.get("body") or []):
            if path and not os.path.exists(os.path.join(root, path)):
                errors.append(f"article {filename} image missing: {path}")

    stations = [station for line in metro.get("lines", []) for station in line.get("stations", [])]
    without_coord = [s for s in stations if not s.get("coordinate")]
    if without_coord:
        warnings.append(
            f"{len(without_coord)}/{len(stations)} metro stations have no coordinate "
            "(nearest-station distance cannot be computed until they are added)"
        )

    print(f"content: {root}")
    print(f"articles: {len(articles)}  places: {len(places)}  metro stations: {len(stations)}")
    for warning in warnings:
        print(f"WARN  {warning}")
    for error in errors:
        print(f"ERROR {error}")
    print("RESULT:", "FAIL" if errors else "PASS")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
