"""Reads the BMA Drainage Department road-flood station list (Python standard library only).

DEMO USE ONLY (owner decision 2026-12-06): the admin panel loads this list so the owner can
pick stations and set simulated flood levels, or replay a past moment (MH-53) into the DEMO
feed. Nothing here is relayed to users as current data;
agency permission for that is still open (decision D5).

Road station positions (MH-54) come from the `floodData` JSON inside the /flood/ page, joined
by station code; a station without one is only listed by name, never placed by guess. That page
also carries a third-party API key: never save or log it.

The page is one server-rendered HTML table, one row per station, 11 columns:
code (FL road, TN underpass; an underpass shares one code across its two directions), road, station, time (Buddhist year, Bangkok), status, sensor status, water cm,
flood start, flood stop, max cm, link.
"""
import json
import re
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone
from html.parser import HTMLParser

URL = "https://weather.bangkok.go.th/Flood/SummaryStation/IndexSummaryStation"
REPLAY_URL = "https://weather.bangkok.go.th/Flood/Graph/AllStation"
COORDS_URL = "https://weather.bangkok.go.th/flood/"
# generous box around Bangkok: drops (0, 0), swapped values and typos
LAT_RANGE, LON_RANGE = (13.0, 14.5), (99.8, 101.5)
MAX_BYTES = 8 * 1024 * 1024  # the live page is about 3.4 MB
TIMEOUT_S = 20
BANGKOK = timezone(timedelta(hours=7))
_CODE = re.compile(r"^(?:FL|TN)\.[A-Z0-9.]{2,20}$")
_TIME = re.compile(r"^(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2})$")


class BmaError(Exception):
    """Network or format failure."""


class _Rows(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.rows, self._row, self._cell = [], None, None

    def handle_starttag(self, tag, attrs):
        if tag == "tr":
            self._row = []
        elif tag == "td" and self._row is not None:
            self._cell = []

    def handle_data(self, data):
        if self._cell is not None:
            self._cell.append(data)

    def handle_endtag(self, tag):
        if tag == "td" and self._cell is not None:
            self._row.append(" ".join("".join(self._cell).split()))
            self._cell = None
        elif tag == "tr" and self._row is not None:
            self.rows.append(self._row)
            self._row = None


def parse_time(text):
    """'06/12/2569 19:25' (Buddhist year, Bangkok) -> UTC ISO string, or None if odd."""
    m = _TIME.match(text)
    if not m:
        return None
    d, mo, y, h, mi = (int(x) for x in m.groups())
    try:
        return datetime(y - 543, mo, d, h, mi, tzinfo=BANGKOK).astimezone(timezone.utc).isoformat()
    except ValueError:
        return None


def _cm(text):
    try:
        v = float(text)
    except ValueError:
        return None
    return v if 0 <= v <= 1000 else None


def parse_stations(html):
    """Station dicts from the page. Rows that do not look like a station are skipped."""
    p = _Rows()
    p.feed(html)
    out, seen = [], set()
    for r in p.rows:
        if len(r) < 7 or not _CODE.match(r[0]):
            continue
        station = r[2].replace(" *", "").strip()
        if (r[0], station) in seen:
            continue
        seen.add((r[0], station))
        out.append({
            "code": r[0], "road": r[1], "station": station,
            "time": parse_time(r[3]), "status": r[4], "sensor": r[5], "waterCm": _cm(r[6]),
        })
    return out


def _band(cm):
    """BMA's own depth bands (its site script), approved by the owner 2026-12-08."""
    return "severe" if cm > 10 else "mild" if cm > 5 else "clear"


def parse_replay(html, at):
    """Readings at `at` (naive Bangkok time) from the AllStation page.

    A missing, faulty or old reading gets sim None (no data), never "clear".
    """
    m = re.search(r"waterhistoryList\s*=\s*", html)
    try:
        rows = json.JSONDecoder().raw_decode(html, m.end())[0] if m else None
    except ValueError:
        rows = None
    out, seen = [], set()
    for r in rows if isinstance(rows, list) else []:
        if not isinstance(r, dict):
            continue
        code, road, station = (r.get(k) for k in ("flood_code", "road_name", "flood_shortname"))
        if not (isinstance(code, str) and _CODE.match(code) and isinstance(road, str) and isinstance(station, str)):
            continue
        station = station.replace(" *", "").strip()
        if (code, station) in seen:  # an underpass has one row per direction
            station = f"{station} {r.get('tunnel_sub_name') or ''}".strip()
        if (code, station) in seen:
            continue
        seen.add((code, station))
        try:
            t = datetime.fromisoformat(r["site_timestamp"])
            fresh = timedelta(0) <= at - t <= timedelta(minutes=10)
        except (KeyError, TypeError, ValueError):
            t, fresh = None, False
        water = r.get("flood")
        water = water if type(water) in (int, float) and 0 <= water <= 1000 else None
        sensor = r.get("sensor")
        out.append({
            "code": code, "road": road, "station": station,
            "time": t.replace(tzinfo=BANGKOK).astimezone(timezone.utc).isoformat() if t else None,
            "status": sensor if isinstance(sensor, str) else "", "waterCm": water,
            "sim": _band(water) if fresh and water is not None and sensor == "ปกติ" else None,
        })
    if not out:
        raise BmaError("BMA had no readings for that time (or the format changed)")
    return out


def _within(v, bounds):
    return type(v) in (int, float) and bounds[0] <= v <= bounds[1]  # NaN and bool fail too


def parse_coords(html):
    """{code: (lat, lon)} for road (FL) stations from the /flood/ page; empty if not found."""
    m = re.search(r"floodData\s*=\s*(?=\[)", html)
    try:
        rows = json.JSONDecoder().raw_decode(html, m.end())[0] if m else []
    except ValueError:
        rows = []
    out, conflicting = {}, set()
    for r in rows:
        if not isinstance(r, dict):
            continue
        code, lat, lon = (r.get(k) for k in ("flood_code", "latitude", "longitude"))
        if not (isinstance(code, str) and code.startswith("FL.") and _CODE.match(code)
                and _within(lat, LAT_RANGE) and _within(lon, LON_RANGE)):
            continue
        if out.setdefault(code, (lat, lon)) != (lat, lon):
            conflicting.add(code)  # two positions for one code: we cannot know which is right
    return {c: p for c, p in out.items() if c not in conflicting}


def load_coords(fetch=None):
    return parse_coords((fetch or fetch_html)(COORDS_URL))


def load_replay(at):
    form = {"datePick": at.strftime("%d/%m/%Y"), "StationTime": at.strftime("%H:%M")}
    return parse_replay(fetch_html(REPLAY_URL, urllib.parse.urlencode(form).encode()), at)


def fetch_html(url=URL, data=None):
    try:
        req = urllib.request.Request(url, data=data, headers={"User-Agent": "disaster-app-admin-demo"})
        with urllib.request.urlopen(req, timeout=TIMEOUT_S) as r:
            raw = r.read(MAX_BYTES + 1)
    except (OSError, ValueError) as e:
        raise BmaError(f"BMA page unavailable ({type(e).__name__})") from None
    if len(raw) > MAX_BYTES:
        raise BmaError("BMA page too large")
    return raw.decode("utf-8", "replace")


def load(fetch=fetch_html):
    """Fetch and parse. An empty result is an error: a layout change must not read as 'no stations'."""
    stations = parse_stations(fetch())
    if not stations:
        raise BmaError("BMA page had no stations (format changed?)")
    return stations
