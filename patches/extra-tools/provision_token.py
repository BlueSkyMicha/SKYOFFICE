#!/usr/bin/env python3
"""Provision the per-deployment local-tools token for a SKYOFFICE runtime.

The local "Other tools" HTTP service reads extra-tools/api-token.txt at startup
and fails closed when the file is missing or malformed.  The front end loads
editors/web-apps/apps/api/documents/oo_extra_token.js.  Neither file is shipped
in release archives: the installer (and the portable SKYOFFICE.bat launcher on
first run) executes this script to create them for that deployment.

The token is never printed.  Running the script again keeps an existing valid
token so upgrades and restarts do not invalidate the deployment credential.
"""
from __future__ import annotations

import re
import secrets
import sys
from pathlib import Path

TOKEN_RE = re.compile(r"^[0-9a-fA-F]{32,128}$")


def main() -> int:
    runtime = Path(__file__).resolve().parent.parent
    tool_dir = runtime / "extra-tools"
    api_dir = runtime / "editors" / "web-apps" / "apps" / "api" / "documents"
    if not tool_dir.is_dir() or not api_dir.is_dir():
        print("provision_token: runtime layout not found next to this script", file=sys.stderr)
        return 1

    token_file = tool_dir / "api-token.txt"
    token_js = api_dir / "oo_extra_token.js"

    token = ""
    if token_file.is_file():
        try:
            existing = token_file.read_text(encoding="ascii").strip()
        except (OSError, UnicodeDecodeError):
            existing = ""
        if TOKEN_RE.match(existing):
            token = existing.lower()

    action = "kept"
    if not token:
        token = secrets.token_hex(32)
        token_file.write_text(token, encoding="ascii")
        action = "generated"

    token_js.write_text(
        "window.__OO_EXTRA_TOKEN__ = '" + token + "';\r\n",
        encoding="utf-8",
        newline="",
    )
    print(f"provision_token: {action} local-tools token for {runtime}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
