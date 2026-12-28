#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Regression checks for SKYOFFICE risk #5 (CEF DevTools exposure).

Run from anywhere:
    python tools/test_devtools_gate.py
    python tools/test_devtools_gate.py --view <cefview.cpp> --client-app <client_app.h>

The desktop-sdk build normally has no OO_ENABLE_DEVTOOLS definition, so the
switch defaults to 0. In that release configuration every DevTools entry point
we control is compiled out:
  * cefview.cpp: context-menu entries and the F12 -> ShowDevTools shortcut;
  * cefwrapper/client_app.h: --remote-debugging-port=8080.
Building with -DOO_ENABLE_DEVTOOLS=1 restores all three for local debugging.

The primary engine is a real C preprocessor when one is available on PATH
(gcc/clang `cpp`; MSVC `cl` after a developer prompt). #include lines are
removed only so the checks do not need the full CEF/Qt/Windows SDK headers.
If no preprocessor is available a small built-in #if evaluator is used.

file:// is deliberately NOT removed: it is the editor's file-backed upstream
architecture. The unrelated runtime GetDebugInfoSupport() consumers (menu
debug-info keeping, user-agent "DebugMode", renderer debug_mode, conversion
temp cleanup) and the CloseDevTools() browser-close cleanup are also preserved.
This is a source-level guard: it has no effect on an already built binary.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

PASSED = 0
SDK_REL = os.path.join("patches", "desktop-sdk", "ChromiumBasedEditors", "lib", "src")
REL_VIEW = os.path.join(SDK_REL, "cefview.cpp")
REL_APP = os.path.join(SDK_REL, "cefwrapper", "client_app.h")

VIEW_EXPOSURE = (
    "ShowDevTools(",
    "model->AddItem(CLIENT_ID_SHOW_DEVTOOLS",
    "model->AddItem(CLIENT_ID_CLOSE_DEVTOOLS",
    "model->AddItem(CLIENT_ID_INSPECT_ELEMENT",
    '"&Show DevTools"',
    '"Close DevTools"',
    '"Inspect Element"',
)
REMOTE_PORT_LITERAL = '"--remote-debugging-port"'
REMOTE_PORT_EXPOSURE = 'AppendSwitchWithValue("--remote-debugging-port", "8080")'


def check(cond, msg):
    global PASSED
    if not cond:
        raise AssertionError("FAIL: " + msg)
    PASSED += 1
    print("PASS:", msg)


def strip_includes(text):
    return "\n".join(
        line for line in text.splitlines()
        if not line.lstrip().startswith("#include")
    ) + "\n"


def _run_cpp(exe, text, devtools_on):
    with tempfile.TemporaryDirectory() as tmp:
        src = os.path.join(tmp, "input.cpp")
        out = os.path.join(tmp, "input.i")
        with open(src, "w", encoding="utf-8") as stream:
            stream.write(strip_includes(text))
        if os.path.basename(exe).lower().startswith("cl"):
            cmd = [exe, "/nologo", "/P", "/TP", "/wd4005", "/wd5105"]
            if devtools_on:
                cmd.append("/DOO_ENABLE_DEVTOOLS=1")
            cmd += [src, "/Fi" + out]
        else:
            cmd = [exe, "-P", "-nostdinc"]
            if devtools_on:
                cmd.append("-DOO_ENABLE_DEVTOOLS=1")
            cmd += [src, "-o", out]
        try:
            run = subprocess.run(cmd, capture_output=True, timeout=30)
        except Exception:
            return None
        if run.returncode != 0:
            return None
        if os.path.exists(out):
            with open(out, "r", encoding="utf-8", errors="replace") as stream:
                return stream.read()


def cpp_view(text, devtools_on):
    """Return preprocessed text using a real compiler, or None."""
    candidates = []
    for name in ("cpp", "gcc", "clang", "cl"):
        exe = shutil.which(name)
        if exe and exe not in candidates:
            candidates.append(exe)
    for exe in candidates[:1]:
        result = _run_cpp(exe, text, devtools_on)
        if result is not None:
            print("preprocessor:", exe)
            return result
    return None


def simple_view(text, devtools_on):
    """Minimal #if evaluator used when no real C preprocessor is available.

    Only OO_ENABLE_DEVTOOLS is evaluated. Every other conditional directive is
    tracked as unknown and left in its parent's active state, so an #endif can
    never pop one of the security gates accidentally.
    """
    macros = {"OO_ENABLE_DEVTOOLS": 1} if devtools_on else {}
    stack = []  # (parent_active, known_switch)
    active = True
    out = []
    for line in text.splitlines():
        st = line.strip()
        if st.startswith("#ifndef OO_ENABLE_DEVTOOLS"):
            stack.append((active, True))
            active = active and ("OO_ENABLE_DEVTOOLS" not in macros)
        elif st.startswith("#ifdef OO_ENABLE_DEVTOOLS"):
            stack.append((active, True))
            active = active and ("OO_ENABLE_DEVTOOLS" in macros)
        elif re.match(r"#if\s+OO_ENABLE_DEVTOOLS\s*(//.*)?$", st):
            stack.append((active, True))
            active = active and bool(macros.get("OO_ENABLE_DEVTOOLS", 0))
        elif re.match(r"#\s*(if|ifdef|ifndef)\b", st):
            stack.append((active, False))
        elif st.startswith("#else") and stack:
            parent, known = stack[-1]
            if known:
                active = parent and not active
        elif st.startswith("#elif") and stack:
            parent, known = stack[-1]
            if known:
                active = parent and bool(macros.get("OO_ENABLE_DEVTOOLS", 0))
        elif st.startswith("#endif"):
            if stack:
                active, _ = stack.pop()
        elif st.startswith("#define OO_ENABLE_DEVTOOLS"):
            if active:
                found = re.match(r"#define\s+OO_ENABLE_DEVTOOLS\s+(\d+)", st)
                if found:
                    macros["OO_ENABLE_DEVTOOLS"] = int(found.group(1))
        elif active and not st.startswith("#"):
            out.append(line)
    return "\n".join(out) + "\n"


def check_default_zero(text, label):
    check(
        re.search(
            r"#ifndef\s+OO_ENABLE_DEVTOOLS\s*\n#\s*define\s+OO_ENABLE_DEVTOOLS\s+0\s*\n#endif",
            text,
        ) is not None,
        label + ": OO_ENABLE_DEVTOOLS defaults to 0 (opt-in, not opt-out)",
    )


def main():
    parser = argparse.ArgumentParser(description="SKYOFFICE DevTools gate regression")
    parser.add_argument("--file", "--view", dest="view", default=None, help="path to cefview.cpp")
    parser.add_argument("--client-app", dest="app", default=None, help="path to cefwrapper/client_app.h")
    args = parser.parse_args()
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    view_path = args.view or os.path.join(root, REL_VIEW)
    app_path = args.app or os.path.join(root, REL_APP)
    for path in (view_path, app_path):
        if not os.path.isfile(path):
            print("source not found:", path, file=sys.stderr)
            return 1
    with open(view_path, "r", encoding="utf-8") as stream:
        view_text = stream.read()
    with open(app_path, "r", encoding="utf-8") as stream:
        app_text = stream.read()
    print("cefview  :", view_path)
    print("clientapp:", app_path)

    real_view_rel = cpp_view(view_text, False)
    real_view_dbg = cpp_view(view_text, True)
    real_app_rel = cpp_view(app_text, False)
    real_app_dbg = cpp_view(app_text, True)
    use_real = None not in (real_view_rel, real_view_dbg, real_app_rel, real_app_dbg)
    if use_real:
        print("engine: real C preprocessor for both files")
        view_rel, view_dbg, app_rel, app_dbg = real_view_rel, real_view_dbg, real_app_rel, real_app_dbg
    else:
        print("engine: built-in #if evaluator (no cpp/gcc/clang/cl available)")
        view_rel, view_dbg = simple_view(view_text, False), simple_view(view_text, True)
        app_rel, app_dbg = simple_view(app_text, False), simple_view(app_text, True)

    # 1. Release/default: all three entry points are compiled out.
    for marker in VIEW_EXPOSURE:
        check(marker not in view_rel, "release cefview: absent -> " + marker[:48])
    check("ShowDevTools(" not in view_rel, "release cefview: F12 ShowDevTools call compiled out")
    check(REMOTE_PORT_EXPOSURE not in app_rel and REMOTE_PORT_LITERAL not in app_rel,
          "release client_app.h: --remote-debugging-port append compiled out")

    # 2. Explicit debug build: all three entry points come back.
    check("ShowDevTools(" in view_dbg, "debug cefview: F12 ShowDevTools call restored")
    for marker in ("model->AddItem(CLIENT_ID_SHOW_DEVTOOLS",
                   "model->AddItem(CLIENT_ID_CLOSE_DEVTOOLS",
                   "model->AddItem(CLIENT_ID_INSPECT_ELEMENT",
                   '"&Show DevTools"', '"Close DevTools"', '"Inspect Element"'):
        check(marker in view_dbg, "debug cefview: restored -> " + marker[:48])
    check(REMOTE_PORT_EXPOSURE in app_dbg,
          "debug client_app.h: --remote-debugging-port=8080 append restored")

    # 3. Gate shape and consistency in both translation units.
    check_default_zero(view_text, "cefview.cpp")
    check_default_zero(app_text, "client_app.h")
    check(len(re.findall(r"^#if\s+OO_ENABLE_DEVTOOLS\s*$", view_text, re.MULTILINE)) == 2,
          "cefview.cpp has exactly 2 switch gates (context menu + F12)")
    check(len(re.findall(r"^#endif\s*//\s*OO_ENABLE_DEVTOOLS\s*$", view_text, re.MULTILINE)) == 2,
          "cefview.cpp #endif markers balanced (2)")
    check(len(re.findall(r"^#if\s+OO_ENABLE_DEVTOOLS\s*$", app_text, re.MULTILINE)) == 1,
          "client_app.h has exactly 1 switch gate (remote-debugging-port)")
    check(len(re.findall(r"^#endif\s*//\s*OO_ENABLE_DEVTOOLS\s*$", app_text, re.MULTILINE)) == 1,
          "client_app.h #endif marker balanced (1)")
    check(app_text.count(REMOTE_PORT_LITERAL) == 1 and app_text.count(REMOTE_PORT_EXPOSURE) == 1,
          "client_app.h contains exactly one remote-debugging-port append, now behind the gate")
    sview_rel, sview_dbg = simple_view(view_text, False), simple_view(view_text, True)
    sapp_rel, sapp_dbg = simple_view(app_text, False), simple_view(app_text, True)
    if use_real:
        check(("ShowDevTools(" in sview_rel) == ("ShowDevTools(" in view_rel)
              and ("ShowDevTools(" in sview_dbg) == ("ShowDevTools(" in view_dbg),
              "real preprocessor and built-in evaluator agree on cefview.cpp F12 gate")
        check((REMOTE_PORT_EXPOSURE in sapp_rel) == (REMOTE_PORT_EXPOSURE in app_rel)
              and (REMOTE_PORT_EXPOSURE in sapp_dbg) == (REMOTE_PORT_EXPOSURE in app_dbg),
              "real preprocessor and built-in evaluator agree on client_app.h port gate")

    # 4. Deliberately preserved upstream architecture / cleanup / unrelated debug.
    check(view_text.count("file://") >= 20,
          "file:// architecture preserved in cefview.cpp (%d occurrences)" % view_text.count("file://"))
    check("enum client_menu_ids" in view_text
          and "CLIENT_ID_SHOW_DEVTOOLS   = MENU_ID_USER_FIRST" in view_text,
          "menu enum kept intact (no MENU_ID_USER_FIRST numbering shift)")
    check("if (m_pManager && m_pManager->GetDebugInfoSupport())" in view_text,
          "OnBeforeUnloadDialog runtime behaviour untouched")
    check("m_handler->GetBrowser()->GetHost()->CloseDevTools()" in view_text,
          "CloseDevTools cleanup on browser close untouched")
    check(view_text.count("GetDebugInfoSupport()") == 4,
          "cefview.cpp GetDebugInfoSupport() call sites unchanged (4)")
    check(app_text.count("m_manager->GetDebugInfoSupport()") == 2,
          "client_app.h GetDebugInfoSupport() call sites unchanged (2: user-agent + port)")
    check('sAppNavigator += " DebugMode"' in app_text and 'sAppNavigator += " DebugMode"' in app_rel,
          "unrelated DebugMode user-agent marker remains outside the gate")
    check("Add DevTools items to all context menus (debug builds only)." in view_text,
          "cefview.cpp comment documents the gate")
    check("--remote-debugging-port is part of the same" in app_text,
          "client_app.h comment documents the shared switch")

    print("\nALL DEVTOOLS GATE TESTS PASSED: %d assertions" % PASSED)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as exc:
        print("\n" + str(exc), file=sys.stderr)
        sys.exit(1)
