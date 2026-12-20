#!/usr/bin/env python3
"""Fill the Wuhan Passport grid with real photographs instead of SF Symbols.

Every place record in the bundled content package points at an article, and the
article cover is a generic hero for that article — so five museums share one
photo and a hotel shows a city skyline. The passport cells therefore looked
like placeholders. This script pulls one photograph per place from Wikimedia
Commons and drops it into the asset catalog as `rw-place-<slug>`.

Licensing is the point of the script, not an afterthought: only files whose
Commons LicenseShortName is public domain, CC0, CC-BY or CC-BY-SA are accepted,
and every accepted file is recorded with its author, license and file-page URL
in docs/place-photo-credits.json, which the About page renders.

Outbound note: Wikimedia is unreachable from a mainland network without a proxy,
so run it with the system proxy, e.g.

    HTTPS_PROXY=http://127.0.0.1:11087 python3 scripts/fetch_place_photos.py
"""

import argparse
import json
import math
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "RealWuhanApp/1.1 (https://realwuhan.com; dev@realwuhan.com) place-photo-fetch"
THUMB_WIDTH = 720

ALLOWED_LICENSES = re.compile(
    r"^(public domain|pd[\s-]|cc0|cc-by|cc by$|cc-by-sa|cc by-sa|creative commons attribution)",
    re.IGNORECASE,
)
REJECTED_LICENSES = re.compile(r"(nc|nd|fair use|non-commercial|no derivation|gnu fdl|gfdl)", re.IGNORECASE)

# A photograph of the landmark is wanted; a plan, badge or poster is not.
REJECTED_TITLES = re.compile(
    r"(map|plan|logo|sign|banner|menu|chart|diagram|coat of arms|flag|poster|"
    r"scanned|cover|station diagram|route|schema|stamp|coin|banknote|"
    r"starbucks|星巴克|mckinley|svg|pdf|jp2|tiff|icon)",
    re.IGNORECASE,
)
MIN_WIDTH = 800
MIN_HEIGHT = 500

REPO_ROOT = Path(__file__).resolve().parent.parent
PLACES = REPO_ROOT / "content/v2026.08.08/places.json"
ASSETS = REPO_ROOT / "RealWuhan/Assets.xcassets/Artwork"
CREDITS = REPO_ROOT / "docs/place-photo-credits.json"
SWIFT_CREDITS = REPO_ROOT / "Sources/RealWuhan/Supporting/PlacePhotoCredits.swift"


def api(params: dict, attempts: int = 4) -> dict:
    query = dict(params, format="json")
    url = f"{API}?{urllib.parse.urlencode(query)}"
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    proxy = os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy")
    handlers = [urllib.request.ProxyHandler({"https": proxy})] if proxy else []
    opener = urllib.request.build_opener(*handlers)
    for attempt in range(attempts):
        try:
            with opener.open(req, timeout=30) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError) as error:
            # Commons throttles a 40-place sweep; without a wait the throttled
            # lookups come back empty and read as "no photo exists".
            if attempt == attempts - 1:
                print(f"  api error: {error}", file=sys.stderr)
                return {}
            time.sleep(2 * (attempt + 1))
    return {}


STOPWORDS = {
    "wuhan", "the", "of", "and", "at", "hubei", "china", "old", "new", "international",
}
GENERIC = {"park", "street", "road", "plaza", "square", "market", "museum", "hotel",
           "temple", "area", "site", "garden", "tower", "hall", "center", "centre",
           "station", "crane", "yellow", "white", "bridge", "lake", "art", "grand",
           "hospital", "clinic", "medical", "northwest", "building", "entrance"}
WUHAN_HINTS = ("wuhan", "武汉", "漢口", "hankou", "hankow", "武昌", "wuchang", "汉阳",
               "hanyang", "hubei", "湖北")


def name_keys(place: dict) -> tuple[str, str, list[str]]:
    """(chinese core, english phrase, english words) used to prove identity."""
    zh = re.sub(r"[（(].*?[）)]", "", place.get("nameZh") or "").strip()
    for suffix in ("夜市", "步行街", "遗址公园", "国际医疗部", "国际门诊", "旧址"):
        if zh.endswith(suffix) and len(zh) > len(suffix) + 2:
            zh = zh[: -len(suffix)]
            break
    en = re.sub(r"[（(].*?[）)]", "", place.get("name") or "")
    en = re.sub(r"[^\w\s-]", " ", en, flags=re.UNICODE).lower()
    words = [w for w in en.split() if len(w) >= 5 and w not in STOPWORDS and w not in GENERIC]
    return zh, en.strip(), words


def matches_place(title: str, caption: str, keys: tuple[str, str, list[str]]) -> bool:
    """Identity gate. Relevance search alone is not enough: a tower-crane parts
    photo matched "Yellow Crane Tower" on the word "yellow", and a Guangzhou
    metro article matched 解放公园 on the romanisation "Jiefang"."""
    zh, en_phrase, en_words = keys
    # Commons filenames are often hyphenated or underscored, so compare against a
    # normalised form; "Hubei-Museum-of-Art-0142" is the same words as the name.
    name = re.sub(r"[^\w]+", " ", title.lower(), flags=re.UNICODE)
    if len(zh) >= 2 and zh.lower() in name:
        return True
    # A caption-only hit is how "Wuhan 353.jpg" and a painter's selfie passed for
    # the Old Hankou Station and the Wuhan Art Museum, so require the name in the
    # filename itself; Commons filenames are the uploader's own description.
    local = any(hint in name for hint in WUHAN_HINTS)
    if en_phrase and en_phrase in name and (local or len(en_phrase.split()) >= 3):
        return True
    # A six-letter romanisation (Jianghan, Guiyuan, Tanhualin) is its own proof of
    # place; Commons filenames for those streets carry no "Wuhan" at all.
    return any(word in name and (local or len(word) >= 6) for word in en_words)


def strip_html(text: str) -> str:
    return re.sub(r"<[^>]+>", "", text or "").strip()


# Hand-picked Commons files, tried before any search.
#
# The automated sweep keeps landing on the metro station named after a street,
# because a station is the one thing in Wuhan with a freely licensed photograph
# under that exact name. Those cells then showed a tiled underpass, which reads
# exactly like the placeholder this script exists to remove. A curated title is
# still put through the same licence gate, and the credits manifest records
# whoever actually shot it.
PREFERRED_FILES = {
    "place-chuhe-hanjie": "楚河汉街 02.jpg",
    "place-baotong-temple": "Wuhan - Baotong Temple - DSCF1168.JPG",
    "place-east-lake": "Wuhan East Lake Chu Castle 4160.jpg",
    "place-hongshan-park": "Wuhan Wuying Ta 2012.11.21 10-45-25.jpg",
    "place-hubei-museum-of-art": "Hubei-Museum-of-Art-0142.jpg",
    "place-jianghan-road": "Hakou Jianghan Lu - P1050124.JPG",
    "place-lihuangpi-road": "首善堂.JPG",
    "place-optics-valley": "Optics Valley Square.jpg",
    "place-wusheng-road": "CapiaLand Mall(Wusheng, Wuhan).jpg",
    "place-yellow-crane-tower": "Yellow Crane Tower Park 黄鹤楼公园 - panoramio.jpg",
}

# Places deliberately left without a photograph, so the passport cell falls back
# to the dashed seal. For 汉正街 the only free-licensed Commons files are the
# interiors of the metro station named after it, and a tiled underpass in a
# 82-point circle is the placeholder look this script was written to remove.
SKIPPED_PLACES = {
    "place-hanzheng-street": "only 汉正街站 station interiors are free-licensed",
    "place-wuhan-marco-polo-hotel": "no Commons photography of the hotel",
    "place-jieling-street": "no Commons photography of the night market",
    "place-guanggu-times-square-night-market": "no Commons photography of the mall",
    "place-liangdao-street": "no Commons photography of the breakfast street",
    "place-zhang-zhidong-museum": "no Commons photography of the museum",
    "place-eagle-altar": "no Commons photography of the seafood market",
    "place-vox-livehouse": "no Commons photography of the venue",
    "place-east-lake-plum-garden": "no Commons photography of the plum garden",
    "place-he-art-museum": "Commons photographs 和美术馆 in Foshan, not 合美术馆 in Wuhan",
}


# A filename match proves a file *mentions* the place, not that it shows it. That
# gap put a Nanchang river view (filename: 看东湖区和赣江) into the 东湖 cell and the
# Tadao Ando museum in Foshan into the 合美术馆 cell, because both names exist twice
# in China. Anchoring is the check the name cannot do: the file's own Commons
# coordinates, or its category tree, has to place it in Wuhan.
WUHAN_TOKENS = re.compile(
    r"(wuhan|武汉|hubei|湖北|jiangan|jianghan|qiaokou|hanyang|wuchang|hongshan"
    r"|jiangxia|huangpi|xinzhou"
    r"|江岸|江汉|硚口|汉阳|武昌|洪山|江夏|黄陂|新洲|东西湖)",
    re.IGNORECASE,
)
# Commons coordinates on imported panoramio files often carry the photographer's
# home GPS rather than the subject's, so this only rejects a file that sits in
# another city; it never claims to confirm one.
ANCHOR_KM = 30.0
_anchor_cache: dict[str, tuple[float | None, bool]] = {}


def _distance_km(lat: float, lon: float, plat: float, plon: float) -> float:
    mean = math.radians((lat + plat) / 2)
    return 111.32 * math.hypot(lat - plat, (lon - plon) * math.cos(mean))


def _categories_of(names: list[str]) -> set[str]:
    """Category names one level above the given pages, in one batch call."""
    titles = "|".join(f"Category:{n}" for n in names[:12])
    data = api({
        "action": "query",
        "titles": titles,
        "prop": "revisions",
        "rvprop": "content",
        "rvslots": "main",
    })
    found: set[str] = set()
    for page in (data.get("query") or {}).get("pages", {}).values():
        wikitext = ((page.get("revisions") or [{}])[0].get("slots", {}) or {}).get("main", {}).get("*", "")
        found.update(re.findall(r"\[\[Category:([^\]|#]+)", wikitext or ""))
    return found


def anchor_state(title: str, place: dict) -> tuple[float | None, bool]:
    """(km from the place, whether Commons itself puts this file in Wuhan)."""
    if title in _anchor_cache:
        return _anchor_cache[title]
    data = api({
        "action": "query",
        "titles": f"File:{title}",
        "prop": "revisions|coordinates",
        "rvprop": "content",
        "rvslots": "main",
    })
    page = next(iter((data.get("query") or {}).get("pages", {}).values()), {})
    wikitext = ((page.get("revisions") or [{}])[0].get("slots", {}) or {}).get("main", {}).get("*", "")
    cats = set(re.findall(r"\[\[Category:([^\]|#]+)", wikitext or ""))
    coords = (page.get("coordinates") or [None])[0]
    distance = None
    coord = place.get("coordinate") or {}
    plat, plon = coord.get("latitude"), coord.get("longitude")
    if coords and plat and coords.get("lat") is not None:
        distance = _distance_km(float(coords["lat"]), float(coords.get("lon") or 0), float(plat), float(plon or 0))
    blob = " ".join(cats | _categories_of(sorted(cats))) + " " + title
    anchored = bool(WUHAN_TOKENS.search(blob)) or (distance is not None and distance <= ANCHOR_KM)
    _anchor_cache[title] = (distance, anchored)
    return distance, anchored


def file_record(title: str, place: dict) -> dict | None:
    """Metadata for one exact Commons file, licence-gated like a search hit.

    A curated title was looked at by a person, so only a hard contradiction
    rejects it: Commons coordinates that put the file in another city.
    """
    data = api({
        "action": "query",
        "titles": f"File:{title}",
        "prop": "imageinfo",
        "iiprop": "url|size|extmetadata",
        "iiurlwidth": THUMB_WIDTH,
    })
    pages = (data.get("query") or {}).get("pages") or {}
    page = next(iter(pages.values()), {})
    info = (page.get("imageinfo") or [None])[0]
    if not info or not (page.get("title") or "").startswith("File:"):
        return None
    meta = info.get("extmetadata") or {}
    license_name = strip_html((meta.get("LicenseShortName") or {}).get("value", ""))
    usage = strip_html((meta.get("UsageTerms") or {}).get("value", ""))
    if REJECTED_LICENSES.search(license_name) or REJECTED_LICENSES.search(usage):
        return None
    if not (ALLOWED_LICENSES.search(license_name) or ALLOWED_LICENSES.search(usage)):
        return None
    distance, anchored = anchor_state(title.removeprefix("File:"), place)
    if distance is not None and distance > ANCHOR_KM:
        print(f"  curated file is {distance:.0f} km from {place.get('id')}: {title}", file=sys.stderr)
        return None
    return {
        "file_title": (page["title"]).removeprefix("File:"),
        "file_page": info.get("descriptionurl"),
        "thumb_url": info.get("thumburl"),
        "width": info.get("width"),
        "height": info.get("height"),
        "author": strip_html((meta.get("Artist") or {}).get("value", "")) or "unknown",
        "license": license_name or usage,
        "matched_query": "curated",
        "distance_km": None if distance is None else round(distance, 1),
        "wuhan_anchored": anchored,
    }



# Query hints for places whose bundled name does not appear as a Commons filename.
EXTRA_TERMS = {
    "place-jianghan-road": ["Jianghan Road", "江汉路"],
    "place-he-art-museum": ["合美术馆 武汉", "He Art Museum"],
    "place-wuhan-art-museum-hankou": ["武汉美术馆 汉口", "Wuhan Art Museum Bund",
                                      "Wuhan Art Museum", "平和打包厂"],
    "place-hongshan-park": ["Hongshan Park Wuhan", "洪山广场"],
    "place-east-lake-plum-garden": ["东湖磨山梅园", "East Lake Plum Garden"],
    "place-zhang-zhidong-museum": ["张之洞", "Zhang Zhidong museum"],
    "place-hanyang-iron-works-park": ["汉阳铁厂", "Hanyang Iron Works",
                                      "Hanyang Iron and Steel Plant"],
    "place-liangdao-street": ["粮道街 武汉", "Liangdao Street", "粮道街"],
    "place-tanhualin": ["昙华林"],
    "place-union-hospital-international": ["武汉协和医院", "Wuhan Union Hospital"],
    "place-tongji-hospital-international": ["武汉同济医院", "Tongji Hospital Wuhan"],
    "place-wuhan-museum": ["武汉博物馆"],
}


def candidates(place: dict) -> list[str]:
    zh = (place.get("nameZh") or "").strip()
    en = (place.get("name") or "").strip()
    # Quoted first: Commons treats an unquoted Chinese name as separate
    # characters and drifts to whatever file mentions one of them.
    out = []
    for term in (zh, f'"{en}"', f"{zh} Wuhan", en, f"{en} Wuhan",
                 *EXTRA_TERMS.get(place.get("id", ""), [])):
        term = term.strip().strip('"') if not term.startswith('"') else term
        if term and term not in out:
            out.append(term)
    return out


def search_files(term: str, limit: int = 10) -> list[str]:
    """File titles in Commons relevance order, with a throttle-aware retry."""
    for attempt in range(3):
        listing = api({
            "action": "query",
            "list": "search",
            "srsearch": term,
            "srnamespace": 6,
            "srlimit": limit,
        })
        query = listing.get("query") or {}
        rows = query.get("search") or []
        if rows:
            return [row["title"] for row in rows]
        # A non-zero totalhits with an empty page means the request was throttled
        # mid-sweep, not that Commons has nothing for the place.
        if not (query.get("searchinfo") or {}).get("totalhits"):
            return []
        time.sleep(1.5 * (attempt + 1))
    return []


def pick(place: dict) -> dict | None:
    """Best-relevance Commons file that is both free-licensed and this place.

    Relevance is not optional here: a bare subject search returns a Wuhan
    skyline for the Yellow Crane Tower, a Xianyou County cultural centre for the
    He Art Museum, and a DPLA poster scan for a hotel. The filename or the file
    page caption has to carry a token from the place name.
    """
    keys = name_keys(place)
    preferred = PREFERRED_FILES.get(place.get("id", ""))
    if preferred:
        found = file_record(preferred, place)
        if found:
            return found
        print(f"  curated file rejected or missing for {place.get('id')}: {preferred}",
              file=sys.stderr)
    for search in candidates(place):
        titles = search_files(search)
        if not titles:
            continue
        # `generator=search` returns pages in pageid order, which throws away
        # relevance; two calls keep the best-matching photograph first.
        data = api({
            "action": "query",
            "titles": "|".join(titles),
            "prop": "imageinfo",
            "iiprop": "url|size|extmetadata",
            "iiurlwidth": THUMB_WIDTH,
        })
        pages = (data.get("query") or {}).get("pages") or {}
        by_title = {p.get("title"): p for p in pages.values()}
        for title in titles:
            page = by_title.get(title) or {}
            if REJECTED_TITLES.search(title):
                continue
            info = (page.get("imageinfo") or [None])[0]
            if not info or not title.lower().endswith((".jpg", ".jpeg", ".png")):
                continue
            if info.get("width", 0) < MIN_WIDTH or info.get("height", 0) < MIN_HEIGHT:
                continue
            meta = info.get("extmetadata") or {}
            caption = strip_html((meta.get("ImageDescription") or {}).get("value", ""))
            if not matches_place(title, caption, keys):
                continue
            license_name = strip_html((meta.get("LicenseShortName") or {}).get("value", ""))
            usage = strip_html((meta.get("UsageTerms") or {}).get("value", ""))
            if REJECTED_LICENSES.search(license_name) or REJECTED_LICENSES.search(usage):
                continue
            if not (ALLOWED_LICENSES.search(license_name) or ALLOWED_LICENSES.search(usage)):
                continue
            clean_title = title.removeprefix("File:")
            distance, anchored = anchor_state(clean_title, place)
            # A machine-picked hit has to prove where it is, because the name alone
            # already shipped a Nanchang river and a Foshan museum into Wuhan cells.
            if distance is not None and distance > ANCHOR_KM:
                continue
            if not anchored:
                continue
            return {
                "file_title": clean_title,
                "file_page": info.get("descriptionurl"),
                "thumb_url": info.get("thumburl"),
                "width": info.get("width"),
                "height": info.get("height"),
                "author": strip_html((meta.get("Artist") or {}).get("value", "")) or "unknown",
                "license": license_name or usage,
                "matched_query": search,
                "distance_km": None if distance is None else round(distance, 1),
                "wuhan_anchored": anchored,
            }
    return None


def download(url: str, dest: Path) -> int:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    proxy = os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy")
    handlers = [urllib.request.ProxyHandler({"https": proxy})] if proxy else []
    with urllib.request.build_opener(*handlers).open(req, timeout=60) as resp:
        data = resp.read()
    dest.write_bytes(data)
    return len(data)


def write_imageset(slug: str, source: Path, heic: bool = True) -> str:
    imageset = ASSETS / f"rw-place-{slug}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    work = imageset / f"rw-place-{slug}.jpg"
    # Cells render at 82pt, so a 720px thumb cropped square is generous already.
    subprocess.run(["sips", "--resampleWidth", "600", str(source), "--out", str(work)],
                   check=True, capture_output=True)
    name = work.name
    if heic:
        out = imageset / f"rw-place-{slug}.heic"
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "80",
                        str(work), "--out", str(out)], check=True, capture_output=True)
        work.unlink()
        name = out.name
    (imageset / "Contents.json").write_text(json.dumps({
        "images": [{"filename": name, "idiom": "universal", "scale": "1x"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n", encoding="utf-8")
    return name


def swift_string(value: str) -> str:
    return '"' + (value or "").replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def write_swift_credits(rows: list[dict]) -> None:
    """The About page must attribute offline, so the manifest is compiled in."""
    body = "\n".join(
        "    PlacePhotoCredit(placeID: %s, placeName: %s, fileTitle: %s, author: %s, license: %s, "
        "sourceURL: %s, kind: %s, note: %s),"
        % (swift_string(r["place_id"]), swift_string(r.get("place_name") or ""),
           swift_string(r["file_title"]),
           swift_string(r["author"]), swift_string(r["license"]),
           swift_string(r.get("file_page") or ""),
           swift_string(r.get("kind") or "commons"),
           swift_string(r.get("note") or ""))
        for r in sorted(rows, key=lambda r: r["place_id"])
    )
    SWIFT_CREDITS.parent.mkdir(parents=True, exist_ok=True)
    SWIFT_CREDITS.write_text(f"""// Generated by scripts/fetch_place_photos.py and scripts/ingest_place_photos.py
// — do not edit by hand. `commons` rows are Wikimedia files under a licence that
// requires attribution; `web` rows were collected from public websites for places
// that have no free-licensed photograph, and the About page says so. The app ships
// no network call that could fetch any of this at runtime.

import Foundation

public struct PlacePhotoCredit: Identifiable, Sendable {{
    public let placeID: String
    /// English display name, filled for locally ingested rows so the About page can
    /// name the subject instead of a filename.
    public let placeName: String
    public let fileTitle: String
    public let author: String
    public let license: String
    public let sourceURL: String
    /// "commons" or "web".
    public let kind: String
    /// Where the file came from, as observed: EXIF camera, watermark, or neither.
    public let note: String

    public init(placeID: String, placeName: String = "", fileTitle: String, author: String,
                license: String, sourceURL: String, kind: String = "commons", note: String = "") {{
        self.placeID = placeID
        self.placeName = placeName
        self.fileTitle = fileTitle
        self.author = author
        self.license = license
        self.sourceURL = sourceURL
        self.kind = kind
        self.note = note
    }}

    public var id: String {{ placeID }}
    public var isCommons: Bool {{ kind == "commons" }}
    public var url: URL? {{ URL(string: sourceURL) }}
}}

public enum PlacePhotoCredits {{
    public static let all: [PlacePhotoCredit] = [
{body}
    ]

    public static var commons: [PlacePhotoCredit] {{ all.filter {{ $0.isCommons }} }}
    public static var webSourced: [PlacePhotoCredit] {{ all.filter {{ !$0.isCommons }} }}
}}
""", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", help="comma-separated place ids to (re)fetch")
    parser.add_argument("--dry-run", action="store_true", help="resolve and report, write nothing")
    parser.add_argument("--force", action="store_true", help="refetch places that already have art")
    args = parser.parse_args()

    places = json.loads(PLACES.read_text(encoding="utf-8"))["items"]
    wanted = set(args.only.split(",")) if args.only else None

    existing = {}
    if CREDITS.exists():
        existing = {row["place_id"]: row for row in json.loads(CREDITS.read_text(encoding="utf-8"))}

    rows, failures = [], []
    for place in places:
        pid = place["id"]
        slug = pid.removeprefix("place-")
        if pid in SKIPPED_PLACES and not args.force:
            # A place can still lose its Commons photo while keeping a locally
            # ingested one, so the credit row is dropped only when nothing ships.
            row = existing.get(pid)
            if row and (ASSETS / f"rw-place-{slug}.imageset").exists():
                print(f"keep   {pid}  ({row.get('kind') or 'commons'} art ships, credit preserved)")
                rows.append(row)
            else:
                # Dropped from the manifest too, so a place that lost its curated
                # photo stops claiming a credit line for an image that no longer ships.
                print(f"skip   {pid}  ({SKIPPED_PLACES[pid]})")
            continue
        if wanted and pid not in wanted:
            if pid in existing:
                rows.append(existing[pid])
            continue
        if not args.force and (ASSETS / f"rw-place-{slug}.imageset").exists():
            print(f"skip   {pid} (art already present)")
            if pid in existing:
                rows.append(existing[pid])
            continue

        found = pick(place)
        time.sleep(0.4)
        if not found:
            failures.append(pid)
            print(f"MISS   {pid}  ({place.get('nameZh')} / {place.get('name')})")
            continue
        print(f"pick   {pid}  {found['file_title']}  [{found['license']}]")
        if args.dry_run:
            rows.append({**found, "place_id": pid, "asset": f"rw-place-{slug}"})
            continue
        tmp = Path("/tmp") / f"rw-{slug}.src.jpg"
        size = download(found["thumb_url"], tmp)
        asset_file = write_imageset(slug, tmp)
        tmp.unlink(missing_ok=True)
        rows.append({
            **found,
            "place_id": pid,
            "asset": f"rw-place-{slug}",
            "asset_file": asset_file,
            "bytes": size,
        })

    if not args.dry_run:
        CREDITS.parent.mkdir(parents=True, exist_ok=True)
        ordered = sorted(rows, key=lambda r: r["place_id"])
        CREDITS.write_text(json.dumps(ordered, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        write_swift_credits(ordered)
    print(f"\nresolved {len(rows)}/{len(places)}"
          + (f", missing: {', '.join(failures)}" if failures else ""))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
