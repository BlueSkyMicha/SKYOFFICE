#!/usr/bin/env python3
"""Regression checks for the local extra-tools HTTP bridge authentication.

Run: python tools/test_extra_tools_auth.py
Only binds an ephemeral loopback port; no native dialogs or file actions are invoked.
"""
import http.client
import json
import tempfile
import threading
import unittest
from pathlib import Path

import extra_tools as et
import extra_tools_server as srv


class AuthTests(unittest.TestCase):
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

    def request(self, method, path, headers=None, body=None):
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=3)
        try:
            conn.request(method, path, body=body, headers=headers or {})
            resp = conn.getresponse()
            raw = resp.read()
            return resp.status, {k.lower(): v for k, v in resp.getheaders()}, raw
        finally:
            conn.close()

    def json_of(self, raw):
        return json.loads(raw.decode("utf-8"))

    def test_health_requires_token(self):
        for headers in ({}, {srv.API_HEADER: "extra-tools"}, {srv.API_HEADER: "0" * 64}):
            status, _, raw = self.request("GET", "/api/health", headers)
            self.assertEqual(status, 403, headers)
            self.assertEqual(self.json_of(raw)["error"], "unauthorized")

    def test_health_accepts_token_for_desktop_origins(self):
        for origin in (None, "null", "file:///C:/ONLYOFFICE/editors/apps/api/documents/index.html"):
            headers = {srv.API_HEADER: self.token}
            if origin is not None:
                headers["Origin"] = origin
            status, rh, raw = self.request("GET", "/api/health", headers)
            self.assertEqual(status, 200, origin)
            self.assertTrue(self.json_of(raw)["ok"])
            if origin:
                self.assertEqual(rh.get("access-control-allow-origin"), origin)

    def test_http_origins_rejected_even_with_valid_token(self):
        for origin in ("http://127.0.0.1:47893", "http://localhost:47893", "https://evil.example"):
            status, _, raw = self.request("GET", "/api/health", {"Origin": origin, srv.API_HEADER: self.token})
            self.assertEqual(status, 403, origin)
            self.assertEqual(self.json_of(raw)["error"], "origin")

    def test_preflight_is_origin_limited(self):
        status, rh, _ = self.request("OPTIONS", "/api/run", {"Origin": "null", "Access-Control-Request-Headers": "x-oo-tools"})
        self.assertEqual(status, 204)
        self.assertEqual(rh.get("access-control-allow-origin"), "null")
        self.assertIn("X-OO-Tools", rh.get("access-control-allow-headers", ""))
        status, rh, _ = self.request("OPTIONS", "/api/run", {"Origin": "https://evil.example"})
        self.assertEqual(status, 403)
        self.assertNotIn("access-control-allow-origin", rh)

    def test_post_requires_token_before_any_action(self):
        body = json.dumps({"text": "must not reach clipboard"})
        headers = {"Content-Type": "application/json", "Origin": "null"}
        status, _, raw = self.request("POST", "/api/copy", headers, body)
        self.assertEqual(status, 403)
        self.assertEqual(self.json_of(raw)["error"], "unauthorized")

    def test_post_with_valid_token_reaches_harmless_route(self):
        body = json.dumps({"title": "__missing_document_for_auth_test__.docx", "kind": "word"})
        headers = {"Content-Type": "application/json", "Origin": "null"}
        headers[srv.API_HEADER] = self.token
        status, _, raw = self.request("POST", "/api/current", headers, body)
        self.assertEqual(status, 200)
        obj = self.json_of(raw)
        self.assertTrue(obj["ok"])
        self.assertEqual(obj["path"], "")

    def test_invalid_token_files_fail_closed(self):
        tmp = Path(self.tmp.name)
        self.assertEqual(srv.load_token(tmp / "missing.txt"), "")
        for value in ("", "extra-tools", "abc123", "g" * 64):
            bad = tmp / "bad-token.txt"
            bad.write_text(value, encoding="ascii")
            self.assertEqual(srv.load_token(bad), "", value)


if __name__ == "__main__":
    unittest.main(verbosity=2)
