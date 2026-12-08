"""Small ingest + snapshot server for water-level nodes (Python standard library only).

POST /ingest    signed reading from a node (HMAC-SHA256 of the raw body, per-device key)
GET  /snapshot  latest state of every station, for the app
GET  /health    liveness
GET  /demo-roads  DEMO list of simulated road floods (only with --admin; never real data)
GET  /admin     dashboard page; /admin/state and POST /admin/station need ADMIN_KEY (only with --admin)
GET  /alerts    official TMD alerts snapshot (only with --tmd-feed; 503 until the first good poll)
GET  /flood-recurrence?lat=&lng=  GISTDA flood-history record for a point (needs GISTDA_API_KEY)

Rules this server enforces (the device is not trusted):
  * bad signature -> 401, counter not higher than the last one -> 409 (replay)
  * the server recomputes the water level from the raw distance and re-checks
    range, rate of change and stuck values
  * a station that is stale, offline, faulty or doubtful is reported as band
    "unknown". It is never reported as "safe".
  * a reading is an OBSERVATION from a community sensor. This server never
    raises an area alert and never says "evacuate".
  * GET /alerts is the official TMD data, relayed unchanged: this server never
    creates or raises an alert itself.

No TLS here: keep it on a LAN, or put a TLS reverse proxy in front of it.
"""
import argparse
import hashlib
import hmac
import json
import math
import sqlite3
import threading
import time
import urllib.parse
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import admin
import bma_flood
import capture_cap
import gistda
import tmd_poller

LABEL = "Community sensor, not an official gauge"
MIN_VALID_CM, MAX_VALID_CM = 25.0, 450.0
MAX_RATE_CM_S = 2.0          # faster than this between neighbours = implausible...
MAX_STEP_CM = 30.0           # ...unless the step is within what the device itself accepts
STUCK_N, STUCK_EPS_CM = 90, 0.1
STALE_S, OFFLINE_S = 120, 600
RATE_WINDOW_S, RATE_MIN_SPAN_S = 600, 120
MAX_AGE_MS = 24 * 3600 * 1000
KEEP_S = 7 * 24 * 3600       # readings older than this are deleted; nothing reads further back
MAX_BODY = 2048
FAULTS = {"ok", "noecho", "range", "jump", "stuck"}


def band_for(water, rise, st):
    if water >= st.get("dangerCm", 185):
        band = "danger"
    elif water >= st.get("warningCm", 160):
        band = "warning"
    elif water >= st.get("watchCm", 120):
        band = "watch"
    else:
        band = "safe"
    if rise is not None and rise >= st.get("riseWatchCmH", 20) and band == "safe":
        band = "watch"
    return band


def _number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def validate(m, device):
    if not isinstance(m, dict) or m.get("id") != device:
        return "bad id"
    seq = m.get("seq")
    if not isinstance(seq, int) or isinstance(seq, bool) or not 0 <= seq < 2**32:
        return "bad seq"
    age = m.get("ageMs")
    if not isinstance(age, int) or isinstance(age, bool) or not 0 <= age <= MAX_AGE_MS:
        return "bad ageMs"
    if m.get("fault") not in FAULTS:
        return "bad fault"
    d = m.get("dist")
    if d is not None and not (_number(d) and 0 <= d <= 2000):
        return "bad dist"
    return None


def iso(t):
    return datetime.fromtimestamp(t, timezone.utc).isoformat()


def check_config(stations):
    """A level the sensor cannot physically read would make the top band unreachable."""
    for sid, st in stations.items():
        top = st["sensorHeightCm"] - MIN_VALID_CM
        if st.get("dangerCm", 185) > top:
            raise ValueError(
                f"{sid}: dangerCm {st.get('dangerCm', 185)} is above the highest readable "
                f"level ({top} = sensorHeightCm - {MIN_VALID_CM})"
            )


class Store:
    def __init__(self, stations, db_path=":memory:", clock=time.time):
        check_config(stations)
        self.stations = stations
        self.clock = clock
        self.lock = threading.Lock()
        self.db = sqlite3.connect(db_path, check_same_thread=False)
        self.db.executescript(
            """
            CREATE TABLE IF NOT EXISTS state(
              station TEXT PRIMARY KEY, last_seq INTEGER NOT NULL,
              last_seen REAL NOT NULL, rssi INTEGER);
            CREATE TABLE IF NOT EXISTS readings(
              station TEXT NOT NULL, t REAL NOT NULL, seq INTEGER NOT NULL,
              dist REAL, water REAL, status TEXT NOT NULL);
            CREATE INDEX IF NOT EXISTS readings_st ON readings(station, t);
            CREATE TABLE IF NOT EXISTS disabled(station TEXT PRIMARY KEY);
            CREATE TABLE IF NOT EXISTS demo_roads(
              code TEXT, road TEXT, station TEXT, bma_time TEXT,
              bma_status TEXT, water REAL, sim TEXT, PRIMARY KEY(code, station));
            -- at most one row: set while demo_roads is an untouched replay of a past moment
            CREATE TABLE IF NOT EXISTS demo_replay(at TEXT NOT NULL);
            -- BMA station positions (MH-54), apart so existing demo_roads tables need no change
            CREATE TABLE IF NOT EXISTS bma_coords(code TEXT PRIMARY KEY, lat REAL, lon REAL);
            """
        )

    # ------------------------------------------------------------ ingest
    def ingest(self, device, signature, raw):
        st = self.stations.get(device)
        if st is None or not signature:
            return 401, {"error": "unauthorized"}
        good = hmac.new(st["key"].encode(), raw, hashlib.sha256).hexdigest()
        if not hmac.compare_digest(good.encode(), signature.strip().lower().encode("utf-8", "replace")):
            return 401, {"error": "unauthorized"}
        try:
            m = json.loads(raw)
        except ValueError:
            return 400, {"error": "bad json"}
        err = validate(m, device)
        if err:
            return 400, {"error": err}

        now = self.clock()
        with self.lock:
            row = self.db.execute(
                "SELECT last_seq FROM state WHERE station=?", (device,)
            ).fetchone()
            last = row[0] if row else -1
            if m["seq"] <= last:
                return 409, {"error": "replay", "lastSeq": last}
            self.db.execute(
                "INSERT INTO state VALUES(?,?,?,?) ON CONFLICT(station) DO UPDATE SET "
                "last_seq=excluded.last_seq, last_seen=excluded.last_seen, rssi=excluded.rssi",
                (device, m["seq"], now, m.get("rssi") if isinstance(m.get("rssi"), int) else None),
            )
            t = now - m["ageMs"] / 1000.0
            status, water = self._judge(st, device, t, m)
            self.db.execute(
                "INSERT INTO readings VALUES(?,?,?,?,?,?)",
                (device, t, m["seq"], m["dist"], water, status),
            )
            self.db.execute(
                "DELETE FROM readings WHERE station=? AND t<?", (device, now - KEEP_S)
            )
            self.db.commit()
        return 200, {"ok": True, "status": status}

    def _judge(self, st, device, t, m):
        if m["fault"] != "ok":
            return m["fault"], None
        d = m["dist"]
        if d is None:
            return "noecho", None
        if not MIN_VALID_CM <= d <= MAX_VALID_CM:
            return "range", None
        water = st["sensorHeightCm"] - d
        nb = self.db.execute(
            "SELECT t, water FROM readings WHERE station=? AND status='ok' "
            "AND ABS(t-?)<=600 ORDER BY ABS(t-?) LIMIT 1",
            (device, t, t),
        ).fetchone()
        if nb:
            dt = max(abs(t - nb[0]), 1.0)
            if abs(water - nb[1]) > max(MAX_STEP_CM, MAX_RATE_CM_S * dt):
                return "jump", water
        return "ok", water

    # ------------------------------------------------------------- admin
    def set_disabled(self, sid, off):
        """Switch a station off (it reads as "no data") or back on. KeyError if unknown."""
        if sid not in self.stations:
            raise KeyError(sid)
        with self.lock:
            if off:
                self.db.execute("INSERT OR IGNORE INTO disabled VALUES(?)", (sid,))
            else:
                self.db.execute("DELETE FROM disabled WHERE station=?", (sid,))
            self.db.commit()

    def set_demo_roads(self, stations):
        """Replace the BMA list; a simulated level stays with its code."""
        with self.lock:
            # replayed levels are past readings, so they do not carry over without their date
            sims = {} if self.db.execute("SELECT 1 FROM demo_replay").fetchone() else {(c, s): v for c, s, v in self.db.execute(
                "SELECT code, station, sim FROM demo_roads WHERE sim IS NOT NULL")}
            self.db.execute("DELETE FROM demo_roads")
            self.db.executemany(
                "INSERT INTO demo_roads VALUES(?,?,?,?,?,?,?)",
                [(r["code"], r["road"], r["station"], r["time"], r["status"], r["waterCm"],
                  sims.get((r["code"], r["station"]))) for r in stations])
            self.db.execute("DELETE FROM demo_replay")
            self.db.commit()

    def set_replay(self, at, stations):
        """Replace the demo list with the readings of one past moment."""
        with self.lock:
            self.db.execute("DELETE FROM demo_roads")
            self.db.executemany(
                "INSERT INTO demo_roads VALUES(?,?,?,?,?,?,?)",
                [(r["code"], r["road"], r["station"], r["time"], r["status"], r["waterCm"], r["sim"])
                 for r in stations])
            self.db.execute("DELETE FROM demo_replay")
            self.db.execute("INSERT INTO demo_replay VALUES(?)", (at,))
            self.db.commit()

    def replay_at(self):
        with self.lock:
            row = self.db.execute("SELECT at FROM demo_replay").fetchone()
        return row and row[0]

    def set_sim(self, code, station, sim):
        """Simulated level for one BMA station (None clears it). KeyError if unknown."""
        with self.lock:
            n = self.db.execute("UPDATE demo_roads SET sim=? WHERE code=? AND station=?", (sim, code, station)).rowcount
            if n:  # a hand-edited list is no longer what happened
                self.db.execute("DELETE FROM demo_replay")
            self.db.commit()
        if n == 0:
            raise KeyError((code, station))

    def set_coords(self, coords):
        """Replace the known positions. An empty result keeps the last good ones."""
        if not coords:
            return
        with self.lock:
            self.db.execute("DELETE FROM bma_coords")
            self.db.executemany("INSERT INTO bma_coords VALUES(?,?,?)",
                                [(c, lat, lon) for c, (lat, lon) in coords.items()])
            self.db.commit()

    def demo_roads(self):
        with self.lock:
            rows = self.db.execute(
                "SELECT code, road, station, bma_time, bma_status, water, sim, lat, lon "
                "FROM demo_roads LEFT JOIN bma_coords USING(code) ORDER BY code, station").fetchall()
        keys = ("code", "road", "station", "time", "status", "waterCm", "sim")
        # point is [lon, lat], the snapshot order
        return [{**dict(zip(keys, r)), "point": None if r[7] is None else [r[8], r[7]]} for r in rows]

    def admin_state(self, poller):
        with self.lock:
            stations = [self._station(self.clock(), sid, st) for sid, st in self.stations.items()]
            for s in stations:
                s["recent"] = [
                    {"status": r[0], "water": None if r[1] is None else round(r[1], 1)}
                    for r in self.db.execute(
                        "SELECT status, water FROM readings WHERE station=? ORDER BY t DESC LIMIT 5",
                        (s["id"],))
                ]
        return {"stations": stations, "alerts": alert_health(poller), "demoRoads": self.demo_roads(),
                "replayAt": self.replay_at()}

    # ---------------------------------------------------------- snapshot
    def snapshot(self):
        now = self.clock()
        with self.lock:
            stations = [self._station(now, sid, st) for sid, st in self.stations.items()]
        return {"generatedAt": iso(now), "label": LABEL, "stations": stations}

    def _rise(self, sid, t_new, w_new):
        row = self.db.execute(
            "SELECT t, water FROM readings WHERE station=? AND status='ok' "
            "AND t>=? AND t<=? ORDER BY t ASC LIMIT 1",
            (sid, t_new - RATE_WINDOW_S, t_new),
        ).fetchone()
        if not row or t_new - row[0] < RATE_MIN_SPAN_S:
            return None
        return (w_new - row[1]) / ((t_new - row[0]) / 3600.0)

    def _station(self, now, sid, st):
        out = {
            "id": sid, "name": st.get("name", sid), "lat": st.get("lat"), "lng": st.get("lng"),
            "label": LABEL, "status": "offline", "band": "unknown", "waterCm": None,
            "riseCmH": None, "lastSeenS": None, "readingTime": None, "lastGood": None,
            "disabled": bool(
                self.db.execute("SELECT 1 FROM disabled WHERE station=?", (sid,)).fetchone()
            ),
        }
        s = self.db.execute(
            "SELECT last_seen, rssi FROM state WHERE station=?", (sid,)
        ).fetchone()
        if not s:
            if out["disabled"]:
                out["status"] = "disabled"
            return out
        age = now - s[0]
        out["lastSeenS"] = round(age)
        out["rssi"] = s[1]
        if out["disabled"]:
            out["status"] = "disabled"  # switched off by the admin: no data, never Safe
            return out
        last = self.db.execute(
            "SELECT t, status FROM readings WHERE station=? ORDER BY t DESC LIMIT 1", (sid,)
        ).fetchone()
        good = self.db.execute(
            "SELECT t, water FROM readings WHERE station=? AND status='ok' "
            "ORDER BY t DESC LIMIT 1", (sid,)
        ).fetchone()
        rise = band = None
        if good:
            rise = self._rise(sid, good[0], good[1])
            band = band_for(good[1], rise, st)
            out["lastGood"] = {
                "waterCm": round(good[1], 1), "readingTime": iso(good[0]),
                "riseCmH": None if rise is None else round(rise, 1), "band": band,
            }

        if age > OFFLINE_S:
            status = "offline"
        elif age > STALE_S:
            status = "stale"
        elif last is None:
            status = "offline"
        elif last[1] != "ok":
            status = last[1]
        elif self._is_stuck(sid):
            status = "stuck"
        else:
            status = "ok"
        out["status"] = status
        if status == "ok" and good:
            out["band"] = band
            out["waterCm"] = round(good[1], 1)
            out["riseCmH"] = out["lastGood"]["riseCmH"]
            out["readingTime"] = out["lastGood"]["readingTime"]
        return out

    def _is_stuck(self, sid):
        rows = self.db.execute(
            "SELECT dist FROM readings WHERE station=? AND status='ok' "
            "ORDER BY t DESC LIMIT ?", (sid, STUCK_N),
        ).fetchall()
        if len(rows) < STUCK_N:
            return False
        ds = [r[0] for r in rows]
        return max(ds) - min(ds) <= STUCK_EPS_CM


# ------------------------------------------------------------------ HTTP
def make_handler(store, poller=None, admin_key=None):
    class Handler(BaseHTTPRequestHandler):
        timeout = 10  # a client that stalls mid-request is dropped, not held forever

        def _send(self, code, obj, raw=None):
            # raw: already-serialized JSON text (may hold raw Thai), sent as UTF-8
            body = (json.dumps(obj) if raw is None else raw).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            self.wfile.write(body)

        def _send_page(self):
            body = admin.PAGE.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Content-Security-Policy",
                             "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; "
                             "connect-src 'self'; frame-ancestors 'none'")
            self.end_headers()
            self.wfile.write(body)

        def _admin_ok(self):
            if admin.authorized(self.headers.get("Authorization", ""), admin_key):
                return True
            self._send(401, {"error": "unauthorized"})
            return False

        def do_GET(self):
            url = urllib.parse.urlsplit(self.path)
            if admin_key and url.path == "/admin":
                self._send_page()
            elif admin_key and url.path == "/admin/state":
                if self._admin_ok():
                    self._send(200, store.admin_state(poller))
            elif admin_key and url.path == "/demo-roads":
                self._send(200, demo_roads_body(store))
            elif url.path == "/snapshot":
                self._send(200, store.snapshot())
            elif url.path == "/flood-recurrence":
                self._send(*flood_history(urllib.parse.parse_qs(url.query)))
            elif url.path == "/alerts" and poller is not None:
                text = poller.snapshot_json()
                if "generatedAt" in json.loads(text):
                    self._send(200, None, raw=text)
                else:  # never fetched: must not read as a fresh empty snapshot
                    self._send(503, {"error": "no alert data yet"})
            elif self.path == "/health":
                self._send(200, {"ok": True})
            else:
                self._send(404, {"error": "not found"})

        def do_POST(self):
            is_admin = admin_key and self.path in ADMIN_POSTS
            if self.path != "/ingest" and not is_admin:
                return self._send(404, {"error": "not found"})
            if is_admin and not self._admin_ok():
                return
            try:
                n = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                return self._send(400, {"error": "bad length"})
            if n <= 0 or n > MAX_BODY:
                return self._send(413, {"error": "bad size"})
            raw = self.rfile.read(n)
            if is_admin:
                return self._send(*ADMIN_POSTS[self.path](store, raw))
            code, obj = store.ingest(
                self.headers.get("X-Device", ""), self.headers.get("X-Signature", ""), raw
            )
            self._send(code, obj)

    return Handler


def set_station(store, raw):
    """(status, body) for POST /admin/station: {"id": ..., "disabled": true|false}."""
    try:
        m = json.loads(raw)
        sid, off = m["id"], m["disabled"]
        if not isinstance(sid, str) or not isinstance(off, bool):
            raise ValueError
    except (ValueError, KeyError, TypeError):
        return 400, {"error": "need id (string) and disabled (true/false)"}
    try:
        store.set_disabled(sid, off)
    except KeyError:
        return 404, {"error": "unknown station"}
    return 200, {"ok": True, "id": sid, "disabled": off}


def demo_roads_body(store):
    """Public DEMO feed for the app: only stations the admin simulated, always marked demo."""
    return {
        "demo": True, "label": "DEMO: simulated levels, not real flood data",
        "generatedAt": iso(store.clock()),
        "replayAt": store.replay_at(),
        "roads": [{"road": r["road"], "station": r["station"], "level": r["sim"],
                   **({"point": r["point"]} if r["point"] else {})}
                  for r in store.demo_roads() if r["sim"]],
    }


def _fetch_coords(load, coords):
    """Station positions, or {} on any failure: never fatal to the station list."""
    # an injected station loader (tests) must not make this go to the network
    coords = coords or (bma_flood.load_coords if load is None else dict)
    try:
        return coords()
    except Exception:  # also a cut-off read (http.client), which fetch_html does not wrap
        return {}


def load_bma(store, raw, load=None, coords=None):
    """POST /admin/bma/load: fetch the BMA list for the demo (body ignored)."""
    try:
        stations = (load or bma_flood.load)()
    except bma_flood.BmaError as e:
        return 502, {"error": str(e)}
    found = _fetch_coords(load, coords)
    store.set_demo_roads(stations)
    store.set_coords(found)
    # positions = found this time, so a changed page format shows up as 0
    return 200, {"ok": True, "count": len(stations), "positions": len(found)}


def replay_bma(store, raw, load=None, coords=None):
    """POST /admin/bma/replay: {"date": "YYYY-MM-DD", "time": "HH:MM"} in Bangkok time, past only."""
    try:
        m = json.loads(raw)
        at = datetime.strptime(f"{m['date']} {m['time']}", "%Y-%m-%d %H:%M")
        when = at.replace(tzinfo=bma_flood.BANGKOK)
        if when.timestamp() > store.clock():
            raise ValueError
    except (ValueError, KeyError, TypeError, OverflowError):
        return 400, {"error": "need a past date (YYYY-MM-DD) and time (HH:MM)"}
    try:
        stations = (load or bma_flood.load_replay)(at)
    except bma_flood.BmaError as e:
        return 502, {"error": str(e)}
    found = _fetch_coords(load, coords)
    store.set_replay(iso(when.timestamp()), stations)
    store.set_coords(found)
    return 200, {"ok": True, "count": sum(1 for r in stations if r["sim"]),
                 "flooded": sum(1 for r in stations if r["sim"] in ("mild", "severe")),
                 "positions": len(found)}


SIM_LEVELS = ("clear", "mild", "severe")  # same classes as the app's road layer


def set_sim(store, raw):
    """POST /admin/bma/sim: {"code": ..., "station": ..., "sim": one of SIM_LEVELS or null}."""
    try:
        m = json.loads(raw)
        code, station, sim = m["code"], m["station"], m["sim"]
        if not isinstance(code, str) or not isinstance(station, str) or not (sim is None or sim in SIM_LEVELS):
            raise ValueError
    except (ValueError, KeyError, TypeError):
        return 400, {"error": "need code, station (strings) and sim (clear/mild/severe/null)"}
    try:
        store.set_sim(code, station, sim)
    except KeyError:
        return 404, {"error": "unknown station code"}
    return 200, {"ok": True}


ADMIN_POSTS = {"/admin/station": set_station, "/admin/bma/load": load_bma, "/admin/bma/sim": set_sim,
               "/admin/bma/replay": replay_bma}


def alert_health(poller):
    """What the admin page shows about the TMD poller, read from its own snapshot."""
    if poller is None:
        return {"enabled": False}
    snap = json.loads(poller.snapshot_json())
    return {"enabled": True, "generatedAt": snap.get("generatedAt"),
            "count": len(snap.get("alerts", [])), "skippedFiles": snap.get("skippedFiles", 0)}


def flood_history(query, lookup=gistda.flood_recurrence):
    """(status, body) for /flood-recurrence. found=false means GISTDA has no record: not "safe"."""
    try:
        lat, lng = float(query["lat"][0]), float(query["lng"][0])
        if not (math.isfinite(lat) and math.isfinite(lng) and -90 <= lat <= 90 and -180 <= lng <= 180):
            raise ValueError
    except (KeyError, IndexError, ValueError):
        return 400, {"error": "lat and lng required"}
    try:
        rows = lookup(lat, lng)
    except gistda.GistdaError:
        return 503, {"error": "flood history unavailable"}
    if not rows:
        return 200, {"found": False, "source": "GISTDA"}
    try:
        r = rows[0]
        years = [{"year": int(d["year"]), "freq": int(d["freq"])} for d in r.get("detail", [])]
        body = {
            "found": True,
            "source": "GISTDA",
            "subdistrict": r.get("subdistrict_name"),
            "district": r.get("district_name"),
            "province": r.get("province_name"),
            "years": sorted(years, key=lambda y: y["year"]),
        }
    except (KeyError, ValueError, TypeError, IndexError, AttributeError):
        return 503, {"error": "flood history unavailable"}
    return 200, body


def check_feed_urls(urls):
    """--tmd-feed values: http(s) only. Raises ValueError otherwise."""
    for u in urls:
        capture_cap.check_scheme(u)
    return list(urls)


def start_poller(feed_urls):
    poller = tmd_poller.Poller(feed_urls, tmd_poller.fetch_text, lambda: datetime.now(timezone.utc))
    threading.Thread(target=poller.run_forever, daemon=True).start()  # first poll runs at once
    return poller


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--config", default="stations.json")
    ap.add_argument("--db", default="sensors.db")
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--admin", action="store_true",
                    help="serve /admin (needs ADMIN_KEY in the environment or backend/.env)")
    ap.add_argument("--tmd-feed", action="append", default=[], metavar="URL",
                    help="TMD CAP feed URL (repeatable); enables GET /alerts")
    a = ap.parse_args()
    try:
        feeds = check_feed_urls(a.tmd_feed)
    except ValueError as e:
        ap.error(f"--tmd-feed: {e}")
    admin_key = None
    if a.admin:
        admin_key = admin.load_key()
        if not admin_key or len(admin_key) < admin.MIN_KEY_LEN:
            ap.error(f"--admin: set ADMIN_KEY ({admin.MIN_KEY_LEN}+ characters) in the "
                     "environment or backend/.env")
    with open(a.config, encoding="utf-8") as f:
        stations = json.load(f)
    store = Store(stations, a.db)
    print(f"Listening on http://{a.host}:{a.port}  (no TLS: LAN only)")
    poller = start_poller(feeds) if feeds else None
    ThreadingHTTPServer((a.host, a.port), make_handler(store, poller, admin_key)).serve_forever()


if __name__ == "__main__":
    main()
