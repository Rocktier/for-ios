#!/usr/bin/env python3
"""Cross-check every shipped place coordinate against OpenStreetMap.

Source: photon.komoot.io, the geocoder Komoot runs over OSM data (ODbL).
nominatim.openstreetmap.org is unreachable from this host, so this is the
reproducible substitute; both return the same underlying OSM ways.

Read-only. Prints a table and writes /tmp/rw_place_coords.json.
Usage: python3 scripts/audit_place_coords.py [--report]
"""
import json, math, sys, time, urllib.parse, urllib.request

PLACES = "content/v2026.08.08/places.json"
BBOX = "113.5,30.1,115.1,31.4"  # lon_min,lat_min,lon_max,lat_max around Wuhan
HDR = {"User-Agent": "RealWuhan-place-audit/1.0 (https://realwuhan.com)"}


def get(url):
    req = urllib.request.Request(url, headers=HDR)
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.load(r)


def km(a, b):
    p = math.pi / 180
    h = (math.sin((b[0] - a[0]) * p / 2) ** 2
         + math.cos(a[0] * p) * math.cos(b[0] * p) * math.sin((b[1] - a[1]) * p / 2) ** 2)
    return 6371 * 2 * math.asin(math.sqrt(h))


def show(f):
    p = f["properties"]
    keys = ("name", "street", "suburb", "neighbourhood", "city_district", "district",
            "county", "state")
    return " / ".join(str(p[k]) for k in keys if p.get(k)), p.get("osm_value") or p.get("type")


rows = json.load(open(PLACES, encoding="utf-8"))["items"]
out = []
for p in rows:
    c = p["coordinate"]
    lat, lon = c["latitude"], c["longitude"]
    zh = p.get("nameZh") or p["name"]
    hits = []
    err = None
    try:
        fwd = get(f"https://photon.komoot.io/api/?q={urllib.parse.quote(zh)}"
                  f"&limit=5&bbox={BBOX}")
        for f in fwd.get("features", []):
            lbl, kind = show(f)
            co = f["geometry"]["coordinates"][::-1]
            hits.append({"label": lbl, "kind": kind, "lat": round(co[0], 5),
                         "lon": round(co[1], 5), "km": round(km((lat, lon), co), 2),
                         "exact": f.get("properties", {}).get("name") == zh})
    except Exception as e:  # noqa: BLE001 - a probe failing is data, not a crash
        err = f"{type(e).__name__}: {e}"
    best = next((h for h in hits if h["exact"]), None)
    out.append({"id": p["id"], "nameZh": zh, "district": p["district"],
                "shipped": [lat, lon], "best_exact": best, "hits": hits, "err": err})
    tag = "----" if not best else ("OK  " if best["km"] <= 0.5 else "OFF ")
    print(f"{tag}{p['id'][:40]:40} {zh[:14]:14} stated={p['district']:9} "
          + (f"exact hit {best['lat']},{best['lon']} off={best['km']}km [{best['label']}]"
             if best else f"no exact name hit; top: {hits[0]['label'] if hits else err}"))
    time.sleep(0.8)

json.dump(out, open("/tmp/rw_place_coords.json", "w", encoding="utf-8"),
          ensure_ascii=False, indent=1)
sus = [o for o in out if o["best_exact"] and o["best_exact"]["km"] > 0.5]
print(f"\n== {len(sus)} rows whose exact-name OSM feature is >0.5 km from the shipped pin ==")
for o in sus:
    b = o["best_exact"]
    print(f"  {o['id']:44} shipped={o['shipped']} -> {b['lat']},{b['lon']} ({b['km']} km) | {b['label']}")
print("data (c) OpenStreetMap contributors, ODbL, via photon.komoot.io")
