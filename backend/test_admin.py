"""Admin dashboard: key check, disabling a station, HTTP routes."""
import http.client
import json
import os
import sqlite3
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from datetime import datetime
from http.server import ThreadingHTTPServer
from pathlib import Path
from unittest import mock

import admin
import bma_flood
import sensor_ingest as si
from simulate import body, sign
from test_ingest import CFG, H, KEY, Base, StubPoller

ADMIN_KEY = "a" * 32


class DisableTests(Base):
    def test_disabled_station_reads_as_no_data_never_safe(self):
        self.send(0, H - 100)
        self.assertEqual(self.st()["band"], "safe")
        self.store.set_disabled("station-1", True)
        s = self.st()
        self.assertEqual((s["status"], s["band"], s["waterCm"]), ("disabled", "unknown", None))
        self.assertIsNone(s["lastGood"])

    def test_switch_back_on_restores_reading(self):
        self.send(0, H - 100)
        self.store.set_disabled("station-1", True)
        self.store.set_disabled("station-1", False)
        self.assertEqual(self.st()["band"], "safe")

    def test_readings_still_stored_while_disabled(self):
        self.store.set_disabled("station-1", True)
        self.assertEqual(self.send(0, H - 100)[0], 200)
        self.assertEqual(self.store.admin_state(None)["stations"][0]["recent"][0]["status"], "ok")

    def test_unknown_station_refused(self):
        with self.assertRaises(KeyError):
            self.store.set_disabled("nope", True)

    def test_disabled_survives_restart(self):
        import os
        import tempfile
        path = os.path.join(tempfile.mkdtemp(), "s.db")
        a = si.Store(CFG, path, clock=self.clock)
        a.set_disabled("station-1", True)
        a.db.close()
        b = si.Store(CFG, path, clock=self.clock)
        self.addCleanup(b.db.close)
        self.assertEqual(b.snapshot()["stations"][0]["status"], "disabled")


class KeyTests(unittest.TestCase):
    def test_authorized(self):
        self.assertTrue(admin.authorized("Bearer " + ADMIN_KEY, ADMIN_KEY))
        self.assertFalse(admin.authorized("Bearer wrong", ADMIN_KEY))
        self.assertFalse(admin.authorized("", ADMIN_KEY))
        self.assertFalse(admin.authorized(ADMIN_KEY, ADMIN_KEY))
        self.assertFalse(admin.authorized("Bearer ", ""))
        self.assertFalse(admin.authorized("Bearer é", ADMIN_KEY))


def call(url, method="GET", key=None, data=None):
    req = urllib.request.Request(url, method=method, data=data)
    if key:
        req.add_header("Authorization", "Bearer " + key)
    try:
        r = urllib.request.urlopen(req)
    except urllib.error.HTTPError as e:
        r = e
    with r:
        return r.status, r.read()


class HttpTests(unittest.TestCase):
    def serve(self, admin_key=ADMIN_KEY, poller=None):
        self.store = si.Store(CFG)
        srv = ThreadingHTTPServer(
            ("127.0.0.1", 0), si.make_handler(self.store, poller, admin_key=admin_key))
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        return f"http://127.0.0.1:{srv.server_address[1]}"

    def test_routes_do_not_exist_without_a_key(self):
        url = self.serve(admin_key=None)
        self.assertEqual(call(url + "/admin")[0], 404)
        self.assertEqual(call(url + "/admin/state", key=ADMIN_KEY)[0], 404)

    def test_state_needs_the_key(self):
        url = self.serve()
        self.assertEqual(call(url + "/admin/state")[0], 401)
        self.assertEqual(call(url + "/admin/state", key="x" * 32)[0], 401)
        status, raw = call(url + "/admin/state", key=ADMIN_KEY)
        self.assertEqual(status, 200)
        d = json.loads(raw)
        self.assertEqual(d["stations"][0]["id"], "station-1")
        self.assertEqual(d["alerts"], {"enabled": False})

    def test_page_is_served_without_the_key_and_holds_no_secret(self):
        url = self.serve()
        status, raw = call(url + "/admin")
        self.assertEqual(status, 200)
        self.assertIn(b"Flood data admin", raw)
        self.assertNotIn(ADMIN_KEY.encode(), raw)

    def test_disable_over_http_changes_the_public_snapshot(self):
        url = self.serve()
        payload = json.dumps({"id": "station-1", "disabled": True}).encode()
        self.assertEqual(call(url + "/admin/station", "POST", data=payload)[0], 401)
        self.assertEqual(call(url + "/snapshot")[0], 200)
        self.assertEqual(call(url + "/admin/station", "POST", ADMIN_KEY, payload)[0], 200)
        snap = json.loads(call(url + "/snapshot")[1])
        self.assertEqual(snap["stations"][0]["status"], "disabled")

    def test_bad_station_requests(self):
        url = self.serve()
        for data, want in [
            (b"not json", 400),
            (json.dumps({"id": "nope", "disabled": True}).encode(), 404),
            (json.dumps({"id": "station-1", "disabled": "yes"}).encode(), 400),
            (json.dumps({"id": "station-1"}).encode(), 400),
        ]:
            self.assertEqual(call(url + "/admin/station", "POST", ADMIN_KEY, data)[0], want, data)

    def test_ingest_still_works_and_alert_health_is_shown(self):
        text = json.dumps({"generatedAt": "2026-12-06T00:00:00Z", "alerts": [{}, {}], "skippedFiles": 1})
        url = self.serve(poller=StubPoller(text))
        self.assertEqual(call(url + "/ingest", "POST", data=b"x")[0], 401)
        d = json.loads(call(url + "/admin/state", key=ADMIN_KEY)[1])
        self.assertEqual(d["alerts"], {"enabled": True, "generatedAt": "2026-12-06T00:00:00Z",
                                       "count": 2, "skippedFiles": 1})

    def test_alert_health_before_first_poll(self):
        url = self.serve(poller=StubPoller(json.dumps({"alerts": []})))
        d = json.loads(call(url + "/admin/state", key=ADMIN_KEY)[1])
        self.assertEqual(d["alerts"], {"enabled": True, "generatedAt": None, "count": 0, "skippedFiles": 0})


SAMPLE = [
    {"code": "FL.A.01", "road": "r", "station": "s", "time": None, "status": "ok", "waterCm": 5.0},
    {"code": "FL.A.02", "road": "r2", "station": "s2", "time": None, "status": "x", "waterCm": None},
]


class BmaParseTests(unittest.TestCase):
    def test_real_rows_parse(self):
        import pathlib
        import bma_flood
        html = pathlib.Path(__file__).with_name("fixtures").joinpath("bma", "sample.html").read_text(
            encoding="utf-8")
        rows = bma_flood.parse_stations(html)
        self.assertEqual(len(rows), 3)
        by = {r["code"]: r for r in rows}
        r = by["FL.PWT.04"]
        self.assertEqual((r["road"], r["station"]), ("ถนนอ่อนนุช", "ถ.อ่อนนุช (ซ.59)"))
        self.assertEqual(r["status"], "น้ำท่วมเล็กน้อย")
        self.assertEqual(r["waterCm"], 10.0)
        self.assertEqual(r["time"][:4], "2026")  # Buddhist 2569 -> 2026
        self.assertTrue(r["time"].endswith("+00:00"))

    def test_junk_and_duplicates_skipped_and_empty_is_an_error(self):
        import bma_flood
        html = ("<table><tr><td>hi</td></tr><tr><td>FL.X.01</td><td>r</td><td>s</td><td>bad time</td>"
                "<td>ok</td><td>ok</td><td>abc</td></tr><tr><td>FL.X.01</td><td>r</td><td>s</td>"
                "<td></td><td>ok</td><td>ok</td><td></td></tr></table>")
        rows = bma_flood.parse_stations(html)
        self.assertEqual(len(rows), 1)
        self.assertEqual((rows[0]["time"], rows[0]["waterCm"]), (None, None))
        with self.assertRaises(bma_flood.BmaError):
            bma_flood.load(lambda: "<html>layout changed</html>")

    def test_underpass_directions_share_a_code_but_stay_two_rows(self):
        import bma_flood
        row = ("<tr><td>TN.X.01</td><td>r</td><td>u(%s)</td><td>06/12/2569 19:25</td><td>ok</td><td>ok</td>"
               "<td>1.0</td></tr>")
        rows = bma_flood.parse_stations("<table>" + row % "in" + row % "out" + row % "out" + "</table>")
        self.assertEqual([r["station"] for r in rows], ["u(in)", "u(out)"])

    def test_time_parsing(self):
        import bma_flood
        self.assertEqual(bma_flood.parse_time("06/12/2569 19:25"), "2026-12-06T12:25:00+00:00")
        self.assertIsNone(bma_flood.parse_time("31/02/2569 10:00"))
        self.assertIsNone(bma_flood.parse_time("x"))


class BmaAdminTests(HttpTests):
    def test_load_sim_and_state(self):
        url = self.serve()
        self.store.set_demo_roads(SAMPLE)
        post = lambda path, obj, key=ADMIN_KEY: call(url + path, "POST", key, json.dumps(obj).encode())
        self.assertEqual(post("/admin/bma/sim", {"code": "FL.A.01", "station": "s", "sim": "severe"}, None)[0], 401)
        self.assertEqual(post("/admin/bma/sim", {"code": "FL.A.01", "station": "s", "sim": "severe"})[0], 200)
        roads = json.loads(call(url + "/admin/state", key=ADMIN_KEY)[1])["demoRoads"]
        self.assertEqual([(r["code"], r["sim"]) for r in roads], [("FL.A.01", "severe"), ("FL.A.02", None)])
        for obj, want in [({"code": "FL.A.01", "station": "s", "sim": "flooded"}, 400), ({"code": "FL.A.01", "sim": None}, 400),
                          ({"code": "nope", "station": "s", "sim": "mild"}, 404),
                          ({"code": "FL.A.01", "station": "other", "sim": "mild"}, 404),
                          ({"code": 1, "station": "s", "sim": None}, 400)]:
            self.assertEqual(post("/admin/bma/sim", obj)[0], want, obj)
        self.assertEqual(post("/admin/bma/sim", {"code": "FL.A.01", "station": "s", "sim": None})[0], 200)

    def test_reload_keeps_simulated_levels_and_failure_keeps_old_list(self):
        import bma_flood
        url = self.serve()
        self.store.set_demo_roads(SAMPLE)
        self.store.set_sim("FL.A.02", "s2", "mild")
        self.store.set_demo_roads(SAMPLE[1:])
        self.assertEqual([(r["code"], r["sim"]) for r in self.store.demo_roads()], [("FL.A.02", "mild")])
        def boom():
            raise bma_flood.BmaError("down")
        self.assertEqual(si.load_bma(self.store, b"{}", load=boom)[0], 502)
        self.assertEqual(len(self.store.demo_roads()), 1)
        self.assertEqual(si.load_bma(self.store, b"{}", load=lambda: SAMPLE),
                         (200, {"ok": True, "count": 2, "positions": 0}))

    def test_demo_feed_lists_only_simulated_stations_and_says_demo(self):
        url = self.serve()
        self.store.set_demo_roads(SAMPLE)
        self.store.set_sim("FL.A.02", "s2", "mild")
        d = json.loads(call(url + "/demo-roads")[1])
        self.assertIs(d["demo"], True)
        self.assertEqual(d["roads"], [{"road": "r2", "station": "s2", "level": "mild"}])
        self.assertNotIn("FL.A", json.dumps(d))

    def test_demo_feed_absent_without_admin_key(self):
        self.assertEqual(call(self.serve(admin_key=None) + "/demo-roads")[0], 404)

    def test_demo_roads_never_in_public_routes(self):
        url = self.serve()
        self.store.set_demo_roads(SAMPLE)
        self.assertNotIn(b"FL.A.01", call(url + "/snapshot")[1])


if __name__ == "__main__":
    unittest.main()


class ReplayParseTests(unittest.TestCase):
    """Past BMA moment (MH-53). Owner's bands: <=5 clear, >5..10 mild, >10 severe."""

    def page(self, *rows):
        return "<script>\n const waterhistoryList = %s;\n</script>" % json.dumps(list(rows))

    def row(self, water, code="FL.AAA.01", sensor="ปกติ", at="2025-05-10T19:00:00", **extra):
        return {"flood_code": code, "road_name": "R", "flood_shortname": "S " + code,
                "flood": water, "sensor": sensor, "site_timestamp": at, **extra}

    def test_real_sample(self):
        html = (Path(__file__).parent / "fixtures" / "bma" / "replay_sample.html").read_text(encoding="utf-8")
        got = bma_flood.parse_replay(html, datetime(2025, 5, 10, 19, 0))
        self.assertEqual([r["sim"] for r in got], ["severe", "severe", "mild", "clear"])
        self.assertEqual(got[0]["time"], "2025-05-10T12:00:00+00:00")  # BMA times are Bangkok
        self.assertEqual(got[0]["waterCm"], 29.4)

    def test_band_edges(self):
        rows = [self.row(w, code="FL.AAA.%02d" % i) for i, w in enumerate((0, 5, 5.1, 10, 10.1))]
        got = bma_flood.parse_replay(self.page(*rows), datetime(2025, 5, 10, 19, 0))
        self.assertEqual([r["sim"] for r in got], ["clear", "clear", "mild", "mild", "severe"])

    def test_missing_faulty_or_old_reading_is_never_clear(self):
        rows = [self.row(None, "FL.AAA.01"), self.row(0, "FL.AAA.02", sensor="ขัดข้อง"),
                self.row(0, "FL.AAA.03", at="2025-05-09T19:00:00"), self.row(-1, "FL.AAA.04"),
                self.row(0, "FL.AAA.05", at=None), self.row(True, "FL.AAA.06")]
        got = bma_flood.parse_replay(self.page(*rows), datetime(2025, 5, 10, 19, 0))
        self.assertEqual([r["sim"] for r in got], [None] * 6)

    def test_page_without_readings_is_an_error(self):
        for html in ("<html></html>", self.page(), "const waterhistoryList = [oops"):
            with self.assertRaises(bma_flood.BmaError):
                bma_flood.parse_replay(html, datetime(2025, 5, 10, 19, 0))


class ReplayAdminTests(unittest.TestCase):
    def setUp(self):
        forbid_network(self)
        self.store = si.Store(CFG, ":memory:")
        self.addCleanup(self.store.db.close)

    def replay(self, body, sims=("severe", None)):
        def load(at):
            return [{"code": "FL.AAA.%02d" % i, "road": "R%d" % i, "station": "S", "time": None,
                     "status": "ปกติ", "waterCm": None, "sim": s} for i, s in enumerate(sims)]
        return si.replay_bma(self.store, json.dumps(body).encode(), load)

    def test_replay_fills_feed_and_says_when(self):
        self.store.set_demo_roads([{"code": "OLD", "road": "old", "station": "o", "time": None,
                                    "status": "", "waterCm": None}])
        self.store.set_sim("OLD", "o", "mild")
        status, out = self.replay({"date": "2025-05-10", "time": "19:00"})
        self.assertEqual((status, out["count"]), (200, 1))
        feed = si.demo_roads_body(self.store)
        self.assertEqual([r["road"] for r in feed["roads"]], ["R0"])
        self.assertEqual(feed["replayAt"], "2025-05-10T12:00:00+00:00")
        self.assertTrue(feed["demo"])

    def test_manual_change_or_reload_drops_the_replay_label(self):
        self.replay({"date": "2025-05-10", "time": "19:00"})
        self.store.set_sim("FL.AAA.01", "S", "mild")
        self.assertIsNone(si.demo_roads_body(self.store)["replayAt"])
        self.replay({"date": "2025-05-10", "time": "19:00"})
        self.store.set_demo_roads([])
        self.assertIsNone(si.demo_roads_body(self.store)["replayAt"])

    def test_reload_after_replay_does_not_keep_past_levels(self):
        self.replay({"date": "2025-05-10", "time": "19:00"})
        self.store.set_demo_roads([{"code": "FL.AAA.00", "road": "R0", "station": "S", "time": None,
                                    "status": "", "waterCm": None}])
        # otherwise real past readings would show as a sample, with no date
        self.assertEqual(si.demo_roads_body(self.store)["roads"], [])

    def test_bad_or_future_time_is_refused(self):
        for body in ({}, {"date": "10/05/2025", "time": "19:00"}, {"date": "2999-01-01", "time": "00:00"}, []):
            self.assertEqual(self.replay(body)[0], 400)

    def test_route_is_registered(self):
        self.assertIn("/admin/bma/replay", si.ADMIN_POSTS)


def flood_page(*rows):
    """Tiny hand-made stand-in for /flood/. Never save the real page: it carries a third-party key."""
    return "<script> const floodData = %s; const tunnelData = []; </script>" % json.dumps(list(rows))


def pos(code, lat=13.75, lon=100.5):
    return {"flood_code": code, "latitude": lat, "longitude": lon}


class CoordsParseTests(unittest.TestCase):
    def test_valid(self):
        got = bma_flood.parse_coords(flood_page(pos("FL.A.01"), pos("FL.A.02", 13.9, 100.7)))
        self.assertEqual(got, {"FL.A.01": (13.75, 100.5), "FL.A.02": (13.9, 100.7)})

    def test_bad_values_and_out_of_box_dropped(self):
        rows = [pos("FL.A.01", 0, 0), pos("FL.A.02", 100.5, 13.75), pos("FL.A.03", "13.75", 100.5),
                pos("FL.A.04", True, 100.5), pos("FL.A.05", float("nan"), 100.5), pos("FL.A.06", None, None),
                pos("FL.A.07", 18.8, 98.9), pos("FL.A.08", 13.75, float("inf")), {"flood_code": "FL.A.09"},
                "junk", pos(5)]
        self.assertEqual(bma_flood.parse_coords(flood_page(*rows)), {})

    def test_conflicting_duplicate_skipped_same_duplicate_kept(self):
        rows = [pos("FL.A.01"), pos("FL.A.01", 13.8), pos("FL.A.01"), pos("FL.A.02"), pos("FL.A.02")]
        self.assertEqual(bma_flood.parse_coords(flood_page(*rows)), {"FL.A.02": (13.75, 100.5)})

    def test_underpass_codes_skipped(self):
        self.assertEqual(bma_flood.parse_coords(flood_page(pos("TN.A.01"), pos("xx"))), {})

    def test_page_without_flood_data_is_empty(self):
        for html in ("<html></html>", "const tunnelData = %s;" % json.dumps([pos("FL.A.01")]),
                     "const floodData = [oops", "if (floodData == null) {}"):
            self.assertEqual(bma_flood.parse_coords(html), {}, html)

    def test_load_coords_uses_the_flood_page(self):
        seen = []
        got = bma_flood.load_coords(lambda url: seen.append(url) or flood_page(pos("FL.A.01")))
        self.assertEqual(seen, [bma_flood.COORDS_URL])
        self.assertEqual(list(got), ["FL.A.01"])


def forbid_network(test):
    """Fails the test if anything tries to open a URL (positions must stay injected)."""
    p = mock.patch.object(bma_flood.urllib.request, "urlopen")
    opened = p.start()
    test.addCleanup(p.stop)
    test.addCleanup(opened.assert_not_called)


class CoordsAdminTests(unittest.TestCase):
    def setUp(self):
        forbid_network(self)
        self.store = si.Store(CFG, ":memory:")
        self.addCleanup(self.store.db.close)

    def load(self, coords):
        return si.load_bma(self.store, b"{}", load=lambda: SAMPLE, coords=coords)

    def feed(self):
        self.store.set_sim("FL.A.01", "s", "severe")
        self.store.set_sim("FL.A.02", "s2", "mild")
        return si.demo_roads_body(self.store)["roads"]

    def test_feed_has_point_only_when_known_in_lon_lat_order(self):
        self.assertEqual(self.load(lambda: {"FL.A.01": (13.75, 100.5)})[1]["positions"], 1)
        self.assertEqual(self.feed(), [
            {"road": "r", "station": "s", "level": "severe", "point": [100.5, 13.75]},
            {"road": "r2", "station": "s2", "level": "mild"}])

    def test_failed_or_empty_positions_still_load_and_keep_old_ones(self):
        self.load(lambda: {"FL.A.01": (13.75, 100.5)})

        def down():
            raise bma_flood.BmaError("down")

        def cut():
            raise http.client.IncompleteRead(b"")

        for coords in (down, cut, dict):
            self.assertEqual(self.load(coords), (200, {"ok": True, "count": 2, "positions": 0}))
            self.assertEqual(self.feed()[0]["point"], [100.5, 13.75])

    def test_replay_fetches_positions_too(self):
        def load(at):
            return [{"code": "FL.A.01", "road": "r1", "station": "s", "time": None, "status": "",
                     "waterCm": 30, "sim": "severe"}]
        out = si.replay_bma(self.store, json.dumps({"date": "2025-05-10", "time": "19:00"}).encode(),
                            load, coords=lambda: {"FL.A.01": (13.75, 100.5)})
        self.assertEqual((out[0], out[1]["positions"]), (200, 1))
        self.assertEqual(si.demo_roads_body(self.store)["roads"][0]["point"], [100.5, 13.75])

    def test_admin_route_call_fetches_positions(self):
        # the server calls handlers with (store, raw) only
        found = {"FL.A.01": (13.75, 100.5)}
        with mock.patch.multiple(bma_flood, load=lambda: SAMPLE, load_coords=lambda: found):
            self.assertEqual(si.ADMIN_POSTS["/admin/bma/load"](self.store, b"{}")[1]["positions"], 1)
        self.assertEqual(self.feed()[0]["point"], [100.5, 13.75])

    def test_failed_station_load_fetches_no_positions(self):
        def boom():
            raise bma_flood.BmaError("down")
        asked = []
        self.assertEqual(si.load_bma(self.store, b"{}", load=boom, coords=lambda: asked.append(1))[0], 502)
        self.assertEqual(asked, [])

    def test_old_database_without_positions_table_opens_and_loads(self):
        path = os.path.join(tempfile.mkdtemp(), "old.db")
        old = sqlite3.connect(path)
        old.execute("CREATE TABLE demo_roads(code TEXT, road TEXT, station TEXT, bma_time TEXT,"
                    " bma_status TEXT, water REAL, sim TEXT, PRIMARY KEY(code, station))")
        old.execute("INSERT INTO demo_roads VALUES('FL.A.01','r1','s',NULL,'',NULL,'mild')")
        old.commit()
        old.close()
        store = si.Store(CFG, path)
        self.addCleanup(store.db.close)
        self.assertNotIn("point", si.demo_roads_body(store)["roads"][0])
        si.load_bma(store, b"{}", load=lambda: SAMPLE, coords=lambda: {"FL.A.01": (13.75, 100.5)})
        self.assertEqual(si.demo_roads_body(store)["roads"][0]["point"], [100.5, 13.75])
