"""Cache, rate limit and log privacy for the public server (MH-31).
Run:  python -m unittest test_flood_guard   (from the backend folder)"""
import contextlib
import io
import json
import socket
import threading
import unittest
import urllib.error
import urllib.request

import gistda
import sensor_ingest as si
from test_ingest import CFG

ROW = {"subdistrict_name": "A", "district_name": "B", "province_name": "C",
       "detail": [{"year": "2011", "freq": 2}]}


def q(lat, lng):
    return {"lat": [str(lat)], "lng": [str(lng)]}


def th(i, j=0):
    """A distinct point inside Thailand."""
    return q(13 + i * 0.01, 100 + j * 0.01)


class Clock:
    t = 1000.0

    def __call__(self):
        return self.t


class Lookup:
    def __init__(self, result=None, error=None):
        self.result, self.error, self.calls = result, error, []

    def __call__(self, lat, lng):
        self.calls.append((lat, lng))
        if self.error:
            raise self.error
        return self.result


def guard(lookup, clock=None, **kw):
    return si.FloodGuard(lookup, clock or Clock(), **kw)


class Cache(unittest.TestCase):
    def test_same_rounded_point_asks_upstream_once(self):
        lookup = Lookup([ROW])
        g = guard(lookup)
        first = g.answer(q(13.75311, 100.50141), "a")
        self.assertEqual(first, g.answer(q(13.75314, 100.50144), "b"))
        self.assertEqual(first[0], 200)
        self.assertTrue(first[1]["found"])
        self.assertEqual(lookup.calls, [(13.7531, 100.5014)])

    def test_no_record_is_cached_too(self):
        lookup = Lookup(None)
        g = guard(lookup)
        g.answer(th(1, 2), "a")
        self.assertEqual(g.answer(th(1, 2), "a"), (200, {"found": False, "source": "GISTDA"}))
        self.assertEqual(len(lookup.calls), 1)

    def test_errors_are_never_cached(self):
        for lookup in (Lookup(error=gistda.GistdaError("down")), Lookup([{"detail": [{}]}]),
                       Lookup(error=ConnectionResetError())):
            g = guard(lookup)
            self.assertEqual(g.answer(th(1, 2), "a")[0], 503)
            self.assertEqual(g.answer(th(1, 2), "a")[0], 503)
            self.assertEqual(len(lookup.calls), 2)

    def test_entry_expires(self):
        clock, lookup = Clock(), Lookup([ROW])
        g = guard(lookup, clock, ttl_s=100)
        g.answer(th(1, 2), "a")
        clock.t += 99
        g.answer(th(1, 2), "a")
        self.assertEqual(len(lookup.calls), 1)
        clock.t += 2
        g.answer(th(1, 2), "a")
        self.assertEqual(len(lookup.calls), 2)

    def test_cache_is_bounded_and_drops_the_least_used(self):
        lookup = Lookup(None)
        g = guard(lookup, max_entries=2)
        for point in (1, 2, 1, 3):  # 2 is now the least recently used
            g.answer(th(point), "a")
        self.assertEqual(len(g._cache), 2)
        g.answer(th(1), "a")
        self.assertEqual(len(lookup.calls), 3)
        g.answer(th(2), "a")
        self.assertEqual(len(lookup.calls), 4)

    def test_bad_input_costs_nothing(self):
        lookup = Lookup(None)
        g = guard(lookup, global_per_min=1)
        for _ in range(3):
            self.assertEqual(g.answer({"lat": ["nan"], "lng": ["1"]}, "a")[0], 400)
        self.assertEqual(g.answer(th(1, 2), "a")[0], 200)


class RateLimit(unittest.TestCase):
    def test_global_cap(self):
        clock, lookup = Clock(), Lookup([ROW])
        g = guard(lookup, clock, global_per_min=2)
        self.assertEqual(g.answer(th(1), "a")[0], 200)
        self.assertEqual(g.answer(th(2), "b")[0], 200)
        code, body = g.answer(th(3), "c")
        self.assertEqual((code, body), (429, {"error": "too many requests"}))
        self.assertNotIn("found", body)
        self.assertEqual(len(lookup.calls), 2)
        clock.t += 61
        self.assertEqual(g.answer(th(3), "c")[0], 200)

    def test_per_client_cap_leaves_others_alone(self):
        g = guard(Lookup(None), client_per_min=1)
        self.assertEqual(g.answer(th(1), "a")[0], 200)
        self.assertEqual(g.answer(th(2), "a")[0], 429)
        self.assertEqual(g.answer(th(2), "b")[0], 200)

    def test_cache_hits_are_free(self):
        g = guard(Lookup(None), client_per_min=1, global_per_min=1)
        for _ in range(5):
            self.assertEqual(g.answer(th(1), "a")[0], 200)

    def test_failed_upstream_calls_still_count(self):
        g = guard(Lookup(error=gistda.GistdaError("down")), global_per_min=1)
        self.assertEqual(g.answer(th(1), "a")[0], 503)
        self.assertEqual(g.answer(th(1), "a")[0], 429)

    def test_client_table_stays_within_the_global_cap(self):
        clock = Clock()
        g = guard(Lookup(None), clock, global_per_min=3)
        for i in range(500):
            g.answer(th(i % 90, i % 7), f"client-{i}")
            clock.t += 1
        self.assertLessEqual(len(g._recent), 3)

    def test_threads_cannot_exceed_the_cap(self):
        lookup = Lookup(None)
        g = guard(lookup, global_per_min=5, client_per_min=5)
        threads = [threading.Thread(target=g.answer, args=(th(i), "a")) for i in range(40)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()
        self.assertEqual(len(lookup.calls), 5)


class Area(unittest.TestCase):
    def test_points_outside_thailand_cost_nothing(self):
        lookup = Lookup(None)
        g = guard(lookup, global_per_min=1, per_day=1)
        for lat, lng in ((1, 2), (51.5, -0.1), (4.9, 100), (21.1, 100), (13, 96.9), (13, 106.1)):
            code, body = g.answer(q(lat, lng), "a")
            self.assertEqual((code, body), (400, {"error": "outside Thailand"}))
        self.assertEqual(lookup.calls, [])
        self.assertEqual(g.answer(th(1), "a")[0], 200)

    def test_the_far_corners_of_thailand_are_inside(self):
        g = guard(Lookup(None))
        for lat, lng in ((5.61, 101.1), (20.46, 99.9), (18.2, 97.35), (15.3, 105.64), (9.1, 97.9)):
            self.assertEqual(g.answer(q(lat, lng), "a")[0], 200)


class DailyCap(unittest.TestCase):
    def test_cap_over_a_rolling_day(self):
        clock, lookup = Clock(), Lookup(None)
        g = guard(lookup, clock, per_day=2)
        self.assertEqual(g.answer(th(1), "a")[0], 200)
        clock.t += 3600
        self.assertEqual(g.answer(th(2), "b")[0], 200)
        clock.t += 3600
        self.assertEqual(g.answer(th(3), "c"), (429, {"error": "too many requests"}))
        self.assertEqual(g.answer(th(1), "c")[0], 200)  # cached answers stay free
        clock.t += 22 * 3600  # the first call is now a day old
        self.assertEqual(g.answer(th(3), "c")[0], 200)
        self.assertEqual(g.answer(th(4), "d")[0], 429)
        self.assertEqual(len(lookup.calls), 3)

    def test_refused_calls_do_not_use_the_day(self):
        clock = Clock()
        g = guard(Lookup(None), clock, per_day=2, client_per_min=1)
        g.answer(th(1), "a")
        for i in range(5):
            self.assertEqual(g.answer(th(2 + i), "a")[0], 429)
        self.assertEqual(g.answer(th(9), "b")[0], 200)

    def test_default_cap(self):
        self.assertEqual(si.FloodGuard().per_day, 1000)


class ClientIdentity(unittest.TestCase):
    def test_cloudflare_header_only_from_loopback(self):
        self.assertEqual(si.client_id("127.0.0.1", "203.0.113.9"), "203.0.113.9")
        self.assertEqual(si.client_id("::1", "2001:db8::1"), "2001:db8::/64")
        self.assertEqual(si.client_id("192.168.1.20", "203.0.113.9"), "192.168.1.20")

    def test_ipv6_is_grouped_by_64(self):
        same = {si.client_id("127.0.0.1", ip) for ip in
                ("2001:db8:1:2::1", " 2001:DB8:1:2:ffff:ffff:ffff:ffff ", "2001:db8:1:2:3:4:5:6%7")}
        self.assertEqual(same, {"2001:db8:1:2::/64"})
        self.assertNotIn(si.client_id("127.0.0.1", "2001:db8:1:3::1"), same)
        self.assertEqual(si.client_id("2001:db8:1:2::9", None), "2001:db8:1:2::/64")

    def test_ipv4_mapped_is_the_ipv4_client(self):
        self.assertEqual(si.client_id("127.0.0.1", "::ffff:203.0.113.9"), "203.0.113.9")
        self.assertEqual(si.client_id("::ffff:127.0.0.1", "203.0.113.9"), "203.0.113.9")
        self.assertEqual(si.client_id("::ffff:192.168.1.20", "203.0.113.9"), "192.168.1.20")

    def test_missing_or_junk_header_falls_back_to_the_peer(self):
        for header in (None, "", " ", "x" * 5000, "1.2.3.4, 5.6.7.8", "1.2.3.4:80", "2001:db8::/64",
                       "[2001:db8::1]", "999.1.1.1", "ก"):
            self.assertEqual(si.client_id("127.0.0.1", header), "127.0.0.1")


class Served(unittest.TestCase):
    def serve(self, flood):
        srv = si.Server(("127.0.0.1", 0), si.make_handler(si.Store(CFG), flood=flood))
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        return srv.server_address[1]

    def get(self, port, path, ip=None):
        request = urllib.request.Request(f"http://127.0.0.1:{port}{path}",
                                         headers={"CF-Connecting-IP": ip} if ip else {})
        try:
            r = urllib.request.urlopen(request, timeout=5)
        except urllib.error.HTTPError as e:
            r = e
        with r:
            return r.status, json.loads(r.read())

    def raw(self, port, data):
        with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
            s.sendall(data)
            s.shutdown(socket.SHUT_WR)
            while s.recv(4096):
                pass

    def test_route_limits_by_forwarded_client(self):
        port = self.serve(guard(Lookup(None), client_per_min=1))
        self.assertEqual(self.get(port, "/flood-recurrence?lat=13&lng=100", "203.0.113.1")[0], 200)
        self.assertEqual(self.get(port, "/flood-recurrence?lat=14&lng=101", "203.0.113.1"),
                         (429, {"error": "too many requests"}))
        self.assertEqual(self.get(port, "/flood-recurrence?lat=14&lng=101", "203.0.113.2")[0], 200)

    def test_logs_never_hold_query_or_client_address(self):
        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            port = self.serve(guard(Lookup(None)))
            where = "lat=13.7531&lng=100.5014"
            self.get(port, f"/flood-recurrence?{where}", "203.0.113.77")
            self.get(port, f"/nope?{where}")
            self.get(port, "/13.7531/100.5014")
            for line in (f"GET /flood-recurrence?{where} HTTP/9.9",   # bad version
                         f"GET /flood-recurrence?{where} extra words HTTP/1.1",  # bad syntax
                         f"PUT /flood-recurrence?{where} HTTP/1.1",   # unsupported method
                         f"/flood-recurrence?{where}"):
                self.raw(port, line.encode() + b"\r\n\r\n")
        log = err.getvalue()
        for secret in ("13.7531", "100.5014", "203.0.113.77", "127.0.0.1", "?lat"):
            self.assertNotIn(secret, log)
        self.assertIn("GET /flood-recurrence 200", log)  # still useful

    def test_a_crash_logs_no_request_data(self):
        class Boom:
            def answer(self, query, client):
                raise RuntimeError(f"{query} {client}")

        err = io.StringIO()
        with contextlib.redirect_stderr(err):
            port = self.serve(Boom())
            self.raw(port, b"GET /flood-recurrence?lat=13.7531&lng=100.5014 HTTP/1.1\r\n\r\n")
        log = err.getvalue()
        self.assertIn("RuntimeError", log)
        for secret in ("13.7531", "100.5014", "127.0.0.1"):
            self.assertNotIn(secret, log)


if __name__ == "__main__":
    unittest.main()
