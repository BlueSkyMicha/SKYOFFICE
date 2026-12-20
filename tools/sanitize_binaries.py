#!/usr/bin/env python3
"""Remove build-machine paths from SKYOFFICE's own compiler-generated binaries.

Only the four first-party binaries listed in TARGETS are processed.  Official
upstream DLLs (including the code-signed VC++ runtime) are never modified.

Build paths are replaced byte-for-byte with a same-length generic path padded
by NUL.  File offsets, PE layouts and signatures of unrelated files therefore
stay untouched.  --check is read-only and fails if any matching path remains.
"""
from __future__ import annotations

import argparse
import os
import re
import sys
import tempfile
from pathlib import Path


TARGETS = (
    "converter/DjVuFile.dll",
    "converter/icuuc74.dll",
    "converter/ooxmlsignature.dll",
    "converter/x2t.exe",
)

# Printable ASCII Windows path under a user profile.  Stops at NUL or any
# non-printable byte.  Restricting to the Users root avoids matching compiler
# metadata such as plain include names or unrelated PDB GUIDs.
_ASCII_PATH = re.compile(rb"[A-Za-z]:\\Users\\[A-Za-z0-9._-]{1,64}\\[ -~]{1,400}")
_UTF16_PATH = re.compile(r"[A-Za-z]:\\Users\\[A-Za-z0-9._-]{1,64}\\[ -~]{1,400}")
_ASCII_PREFIX = b"C:\\build\\skyoffice"
_UTF16_PREFIX = "C:\\build\\skyoffice"


def _generic(raw: bytes | str, slash: bytes | str) -> bytes | str:
    """Keep the source-relative tail after ...\\src\\; drop local prefixes."""
    if isinstance(raw, bytes):
        marker = b"\\src\\"
        head = b"\\Users\\"
        src_prefix = b"\\src\\"
        base = _ASCII_PREFIX
    else:
        marker = "\\src\\"
        head = "\\Users\\"
        src_prefix = "\\src\\"
        base = _UTF16_PREFIX
    pos = raw.find(marker)
    if pos >= 0:
        tail = raw[pos + len(marker) :]
        return base + src_prefix + tail
    else:
        # Unknown layout: preserve only the tail below the user profile.
        p = raw.find(head)
        if p >= 0:
            p += len(head)
            p = raw.find(slash, p)
            tail = raw[p + len(slash) :] if p >= 0 else raw[:0]
        else:
            tail = raw[:0]
        return base + slash + tail


def _rewrite_ascii(data: bytes) -> tuple[bytes, int]:
    matches = list(_ASCII_PATH.finditer(data))
    if not matches:
        return data, 0
    out = bytearray(data)
    for m in matches:
        raw = m.group(0)
        new = _generic(raw, b"\\")
        if len(new) > len(raw):
            raise ValueError("generic build path is longer than the original path")
        out[m.start() : m.end()] = new + b"\x00" * (len(raw) - len(new))
    return bytes(out), len(matches)


def _rewrite_utf16(data: bytes) -> tuple[bytes, int]:
    if len(data) % 2:
        return data, 0
    text = data.decode("utf-16-le", errors="surrogatepass")
    matches = list(_UTF16_PATH.finditer(text))
    if not matches:
        return data, 0
    chars = list(text)
    for m in matches:
        raw = m.group(0)
        new = _generic(raw, "\\")
        if len(new) > len(raw):
            raise ValueError("generic build path is longer than the original path")
        # Two UTF-16 code units per character above U+FFFF would change the
        # length.  Paths are ASCII, so reject anything non-ASCII unexpectedly.
        if not raw.isascii():
            raise ValueError("non-ASCII build path requires manual review")
        chars[m.start() : m.end()] = new + "\x00" * (len(raw) - len(new))
    rebuilt = "".join(chars).encode("utf-16-le", errors="surrogatepass")
    if len(rebuilt) != len(data):
        raise ValueError("UTF-16 length changed")
    return rebuilt, len(matches)


def inspect_tree(root: Path) -> tuple[int, list[tuple[str, int, int]]]:
    """Return (exit_code, [(relative_path, ascii_count, utf16_count)])."""
    root = root.resolve()
    reports: list[tuple[str, int, int]] = []
    found = False
    for rel in TARGETS:
        path = root / Path(rel)
        if not path.is_file():
            print(f"ERROR missing target: {rel}", file=sys.stderr)
            return 2, reports
        data = path.read_bytes()
        a = len(list(_ASCII_PATH.finditer(data)))
        u = len(list(_UTF16_PATH.finditer(data.decode("utf-16-le", errors="surrogatepass")))) if len(data) % 2 == 0 else 0
        reports.append((rel, a, u))
        found = found or a > 0 or u > 0
    return (1 if found else 0), reports


def sanitize_tree(root: Path) -> tuple[int, list[tuple[str, int, int]]]:
    root = root.resolve()
    reports: list[tuple[str, int, int]] = []
    for rel in TARGETS:
        path = root / Path(rel)
        if not path.is_file():
            print(f"ERROR missing target: {rel}", file=sys.stderr)
            return 2, reports
        original = path.read_bytes()
        ascii_data, a = _rewrite_ascii(original)
        utf_data, u = _rewrite_utf16(ascii_data)
        reports.append((rel, a, u))
        if utf_data != original:
            mode = path.stat().st_mode
            fd, tmp = tempfile.mkstemp(prefix=path.name + ".", suffix=".tmp", dir=str(path.parent))
            try:
                with os.fdopen(fd, "wb") as f:
                    f.write(utf_data)
                os.chmod(tmp, mode)
                os.replace(tmp, path)
            finally:
                if os.path.exists(tmp):
                    os.unlink(tmp)
        # Same-length replacement is a hard invariant.
        if len(utf_data) != len(original):
            raise ValueError(f"size changed for {rel}")
    # Read-only postcondition: no profile path may survive in processed files.
    rc, post = inspect_tree(root)
    if rc != 0:
        print("ERROR profile path remains after sanitization", file=sys.stderr)
    return (0 if rc == 0 else 1), reports


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("root", type=Path, help="App directory, e.g. app\\DesktopEditors or dist\\stage\\SKYOFFICE-*-win64")
    ap.add_argument("--check", action="store_true", help="only verify; do not modify files")
    args = ap.parse_args()
    if not args.root.is_dir():
        print(f"ERROR not a directory: {args.root}", file=sys.stderr)
        return 2
    rc, reports = (inspect_tree(args.root) if args.check else sanitize_tree(args.root))
    for rel, a, u in reports:
        print(f"{rel}: ascii_paths={a} utf16_paths={u}")
    if args.check and rc == 0:
        print("OK: no build-machine profile paths in SKYOFFICE first-party binaries")
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
