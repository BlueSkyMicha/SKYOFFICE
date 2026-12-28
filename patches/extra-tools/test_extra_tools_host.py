#!/usr/bin/env python3
"""Regression checks for Host-header validation in the local extra-tools bridge.

Run together with the auth suite:
    python -m unittest -v test_extra_tools_auth test_extra_tools_host

Only an ephemeral loopback listener is created; no dialogs, clipboard writes,
file actions, or deployments are touched.
"""
import http.client
import json
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

import extra_tools as et
import extra_tools_server as srv


class HostTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        tmp = Path(cls.tmp.name)
        et.LOG = tmp / "extra-tools.log"
        cls.token = "0123456789abcdef" * 4
        token_file = tmp / "api-token.txt"
        token_file.write_text(cls.token + "\n", encoding="ascii")
        cls._old_token = srv.API_TOKEN
        srv.API_TOKEN = srv.load_token(token_file)
        cls.httpd = srv.Server(("127.0.0.1", 0), srv.Handler)
        cls.port = cls.httpd.server_address[1]
        cls.thread = threading.Thread(target=cls.httpd.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.httpd.shutdown()
        cls.httpd.server_close()
        cls.thread.join(timeout=3)
        srv.API_TOKEN = cls._old_token
        cls.tmp.cleanup()

    def raw_request(self, method, path, host_header, extra=None, body=None):
        """Send one request with an explicit Host header (or deliberately none)."""
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        try:
            conn.putrequest(method, path, skip_host=True, skip_accept_encoding=True)
            if host_header is not None:
                conn.putheader("Host", host_header)
            for key, value in (extra or []):
                conn.putheader(key, value)
            payload = b"" if body is None else body.encode("utf-8")
            if body is not None:
                conn.putheader("Content-Length", str(len(payload)))
            conn.endheaders(payload)
            resp = conn.getresponse()
            raw = resp.read()
            return resp.status, {k.lower(): v for k, v in resp.getheaders()}, raw
        finally:
            conn.close()

    def auth_headers(self):
        return [("Origin", "null"), (srv.API_HEADER, self.token),
                ("Content-Type", "application/json")]

    def assert_bare_403(self, status, headers, raw):
        self.assertEqual(status, 403)
        self.assertEqual(raw, b"")  # no JSON error detail or host echo
        for name in ("access-control-allow-origin", "access-control-allow-headers",
                     "access-control-allow-methods", "access-control-allow-private-network"):
            self.assertNotIn(name, headers)

    # --- legitimate callers ---------------------------------------------------
    def test_loopback_ipv4_host_with_port_passes(self):
        status, _, raw = self.raw_request("GET", "/api/health",
                                          "127.0.0.1:%d" % self.port,
                                          self.auth_headers())
        self.assertEqual(status, 200)
        self.assertIn(b'"ok": true', raw)

    def test_localhost_and_ipv6_loopback_hosts_pass(self):
        for host in ("localhost:%d" % self.port, "LOCALHOST:%d" % self.port,
                     "[::1]:%d" % self.port):
            status, _, raw = self.raw_request("GET", "/api/health", host,
                                              self.auth_headers())
            self.assertEqual(status, 200, host)
            self.assertIn(b'"ok": true', raw)

    def test_preflight_allows_loopback_host(self):
        status, headers, raw = self.raw_request(
            "OPTIONS", "/api/run", "127.0.0.1:%d" % self.port,
            [("Origin", "null"), ("Access-Control-Request-Headers", "x-oo-tools")])
        self.assertEqual(status, 204)
        self.assertEqual(raw, b"")
        self.assertEqual(headers.get("access-control-allow-origin"), "null")

    def test_default_http_port_may_be_omitted(self):
        original = self.httpd.server_address
        self.httpd.server_address = ("127.0.0.1", 80)
        try:
            for host in ("127.0.0.1", "localhost", "[::1]"):
                status, _, raw = self.raw_request("GET", "/api/health", host,
                                                  self.auth_headers())
                self.assertEqual(status, 200, host)
        finally:
            self.httpd.server_address = original

    # --- DNS rebinding and foreign authorities -------------------------------
    def test_rebound_hostname_rejected_even_with_valid_token(self):
        status, headers, raw = self.raw_request(
            "GET", "/api/health", "evil.example.com:%d" % self.port,
            self.auth_headers())
        self.assert_bare_403(status, headers, raw)

    def test_rebound_post_rejected_before_action(self):
        body = json.dumps({"text": "must not reach clipboard"})
        with mock.patch.object(srv, "copy_text", side_effect=AssertionError("action ran")):
            status, headers, raw = self.raw_request(
                "POST", "/api/copy", "evil.example.com:%d" % self.port,
                self.auth_headers(), body=body)
        self.assert_bare_403(status, headers, raw)

    def test_foreign_host_rejected_for_preflight(self):
        status, headers, raw = self.raw_request(
            "OPTIONS", "/api/run", "evil.example.com:%d" % self.port,
            [("Origin", "null"), ("Access-Control-Request-Headers", "x-oo-tools")])
        self.assert_bare_403(status, headers, raw)

    # --- malformed authority --------------------------------------------------
    def test_wrong_port_rejected(self):
        for host in ("127.0.0.1:9999", "localhost:9999", "[::1]:9999",
                     "127.0.0.1:%d0" % self.port):
            status, headers, raw = self.raw_request("GET", "/api/health", host,
                                                    self.auth_headers())
            self.assert_bare_403(status, headers, raw)

    def test_bare_loopback_host_rejected_on_nondefault_port(self):
        for host in ("127.0.0.1", "localhost", "[::1]", "127.0.0.1:", "[::1]:"):
            status, headers, raw = self.raw_request("GET", "/api/health", host,
                                                    self.auth_headers())
            self.assert_bare_403(status, headers, raw)

    def test_missing_host_rejected(self):
        status, headers, raw = self.raw_request("GET", "/api/health", None,
                                                self.auth_headers())
        self.assert_bare_403(status, headers, raw)

    def test_lookalike_or_malformed_hosts_rejected(self):
        hosts = [
            "127.0.0.1:evil",
            "127.0.0.1:%d.evil" % self.port,
            "127.0.0.1:%d:80" % self.port,
            "127.0.0.1:+%d" % self.port,
            "127.0.0.1:%d, evil.example" % self.port,
            "127.0.0.1 :%d" % self.port,
            "127.0.0.1.evil.example:%d" % self.port,
            "localhost.evil.example:%d" % self.port,
            "evil@127.0.0.1:%d" % self.port,
            "127.0.0.1:%d/path" % self.port,
            "[::1]:%d.evil" % self.port,
            "[::1]junk:%d" % self.port,
            "[::ffff:127.0.0.1]:%d" % self.port,
            "[127.0.0.1]:%d" % self.port,
            "[::1:%d" % self.port,
            "",
        ]
        for host in hosts:
            status, headers, raw = self.raw_request("GET", "/api/health", host,
                                                    self.auth_headers())
            self.assert_bare_403(status, headers, raw)

    def test_duplicate_host_headers_rejected(self):
        same = "127.0.0.1:%d" % self.port
        for second in (same, "localhost:%d" % self.port):
            extra = self.auth_headers() + [("Host", second)]
            status, headers, raw = self.raw_request("GET", "/api/health", same, extra)
            self.assert_bare_403(status, headers, raw)


if __name__ == "__main__":
    unittest.main(verbosity=2)
