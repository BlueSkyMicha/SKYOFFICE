#!/usr/bin/env python3
"""Local-only HTTP bridge for the in-editor "Other Tools" dialogs.

Binds 127.0.0.1, accepts only a loopback Host authority for this exact port,
requires file:// (or no-Origin) callers, and requires the random per-deployment
token written by restore_deploy.ps1. The token replaces the old fixed,
guessable X-OO-Tools header value. A missing/invalid token file fails closed.
This blocks blind local HTTP calls, cross-site pages, and DNS-rebinding Host
headers; it is not an OS sandbox against another process running as the same
user.

Uses Windows-native file/clipboard/screenshot dialogs from the thread serving HTTP.
"""
import argparse
import hmac
import json
import os
import re
import subprocess
import sys
import time
import traceback
import xml.etree.ElementTree as ET
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import extra_tools as et  # noqa: E402

HOST = "127.0.0.1"
DEFAULT_PORT = 47893
API_HEADER = "X-OO-Tools"
TOKEN_FILE = Path(__file__).resolve().parent / "api-token.txt"
TOKEN_RE = re.compile(r"^[0-9a-fA-F]{32,128}$")
API_TOKEN = ""
_tk_root = None


def load_token(path):
    """Read the deployment token; invalid or missing files fail closed."""
    try:
        token = Path(path).read_text(encoding="ascii").strip()
    except Exception as exc:
        et.log("server token file unreadable (%s): %s" % (path, str(exc)[:200]))
        return ""
    return token if TOKEN_RE.fullmatch(token) else ""


def _root():
    global _tk_root
    if _tk_root is None:
        import tkinter as tk
        _tk_root = tk.Tk()
        _tk_root.withdraw()
    return _tk_root


def _dpi_aware():
    if os.name != "nt":
        return
    try:
        import ctypes
        ctypes.windll.shcore.SetProcessDpiAwareness(2)
    except Exception:
        pass


def _filetypes(kind):
    if kind == "office":
        return [("Office / PDF", "*.doc *.docx *.rtf *.odt *.xls *.xlsx *.csv *.ppt *.pptx *.dps *.pdf"), ("所有文件", "*.*")]
    if kind == "images":
        return [("图片", "*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff"), ("所有文件", "*.*")]
    if kind == "pdf":
        return [("PDF", "*.pdf"), ("所有文件", "*.*")]
    return [("所有文件", "*.*")]


def pick_dialog(req):
    import tkinter as tk
    from tkinter import filedialog
    root = tk.Tk()
    root.withdraw()
    title = str(req.get("title") or "选择文件")
    kind = str(req.get("kind") or "files")
    exts = str(req.get("ext") or "any")
    try:
        root.attributes("-topmost", True)
    except Exception:
        pass
    try:
        if kind == "files":
            paths = filedialog.askopenfilenames(parent=root, title=title, filetypes=_filetypes(exts))
        elif kind == "file":
            p = filedialog.askopenfilename(parent=root, title=title, filetypes=_filetypes(exts))
            paths = [p] if p else []
        elif kind == "dir":
            p = filedialog.askdirectory(parent=root, title=title, mustexist=True)
            paths = [p] if p else []
        elif kind == "save":
            p = filedialog.asksaveasfilename(parent=root, title=title, defaultextension=str(req.get("ext") or ".pdf"),
                                             filetypes=_filetypes(str(req.get("ext") or "pdf")))
            paths = [p] if p else []
        else:
            raise RuntimeError("未知对话框类型")
    finally:
        try:
            root.attributes("-topmost", False)
        except Exception:
            pass
        try:
            root.destroy()
        except Exception:
            pass
    return {"ok": True, "paths": [str(Path(p)) for p in paths if p]}


def capture_screenshot():
    """Fullscreen transparent Tk selection overlay -> ImageGrab -> file path."""
    import tkinter as tk
    from PIL import ImageGrab
    shot = et.LOG.parent / "screenshot_ocr.png"
    et.LOG.parent.mkdir(parents=True, exist_ok=True)
    root = tk.Tk()
    root.overrideredirect(True)
    sw, sh = root.winfo_screenwidth(), root.winfo_screenheight()
    root.geometry("%dx%d+0+0" % (sw, sh))
    root.attributes("-topmost", True)
    root.attributes("-alpha", 0.30)
    canvas = tk.Canvas(root, width=sw, height=sh, highlightthickness=0, bg="#101010", cursor="cross")
    canvas.pack(fill="both", expand=True)
    canvas.create_text(sw // 2, 34, text="拖动鼠标框选要识别的区域（Esc 取消）", fill="white",
                       font=("Microsoft YaHei UI", 15, "bold"))
    state = {"x0": None, "y0": None, "rect": None, "box": None}

    def down(e):
        state["x0"], state["y0"] = e.x_root, e.y_root
        if state["rect"]:
            canvas.delete(state["rect"])
        state["rect"] = canvas.create_rectangle(e.x, e.y, e.x, e.y, outline="#37e0b5", width=3)

    def move(e):
        if state["x0"] is None or not state["rect"]:
            return
        canvas.coords(state["rect"], state["x0"], state["y0"], e.x_root, e.y_root)

    def up(e):
        if state["x0"] is None:
            return
        x0, y0 = state["x0"], state["y0"]
        x1, y1 = e.x_root, e.y_root
        state["box"] = (min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1))
        root.after(160, root.destroy)

    def cancel(_e=None):
        state["box"] = None
        try:
            root.destroy()
        except Exception:
            pass

    canvas.bind("<ButtonPress-1>", down)
    canvas.bind("<B1-Motion>", move)
    canvas.bind("<ButtonRelease-1>", up)
    root.bind("<Escape>", cancel)
    root.after(30000, cancel)
    root.mainloop()
    box = state["box"]
    if not box:
        raise RuntimeError("已取消截图")
    x0, y0, x1, y1 = [int(round(v)) for v in box]
    if x1 - x0 < 8 or y1 - y0 < 8:
        raise RuntimeError("选区太小，请重新框选")
    time.sleep(0.18)
    ImageGrab.grab(bbox=(x0, y0, x1, y1), all_screens=True).save(shot)
    if not shot.exists():
        raise RuntimeError("未能保存截图文件")
    return shot


def run_action(req):
    action = str(req.get("action") or "")
    files = [str(p) for p in (req.get("files") or []) if p]
    out = str(req.get("out") or "").strip() or None
    opts = req.get("options") or {}
    et.log("server action=%s files=%d out=%s" % (action, len(files), out))
    if action == "export":
        if not files or not out:
            raise RuntimeError("请选择要输出的文档和输出目录")
        outputs = et.export_pdf(files, out)
        return {"outputs": [str(p) for p in outputs], "message": "已输出 %d 个 PDF" % len(outputs)}
    if action == "images":
        if not files or not out:
            raise RuntimeError("请选择图片和输出 PDF 路径")
        return {"outputs": [str(et.images_to_pdf(files, Path(out)))], "message": "图片已合并为 PDF"}
    if action == "merge":
        if len(files) < 2 or not out:
            raise RuntimeError("请至少选择两个 PDF 并指定输出路径")
        return {"outputs": [str(et.merge_pdfs(files, Path(out)))], "message": "PDF 已合并"}
    if action == "split":
        if not files or not out:
            raise RuntimeError("请选择 PDF 和输出目录")
        outputs = et.split_pdf(files[0], out)
        return {"outputs": [str(p) for p in outputs], "message": "已拆分为 %d 个单页 PDF" % len(outputs)}
    if action == "output-images":
        if not files or not out:
            raise RuntimeError("请选择要输出的文档和输出目录")
        long_image = bool(opts.get("long"))
        width = int(opts.get("width") or 1240)
        outputs = et.output_images(files, out, long_image=long_image, width=width)
        return {"outputs": [str(p) for p in outputs], "message": "已输出 %d 张图片" % len(outputs)}
    if action == "ocr-images":
        if not files:
            raise RuntimeError("请选择图片")
        text = et.ocr_images(files)
        return {"outputs": [], "message": "识别完成，共 %d 个字符" % len(text), "text": text}
    if action == "scan-pdf":
        if not files or not out:
            raise RuntimeError("请选择图片并指定输出 PDF 路径")
        return {"outputs": [str(et.make_scan_pdf(files, Path(out)))], "message": "已生成扫描风格 PDF"}
    if action == "convert-text":
        if not files or not out:
            raise RuntimeError("请选择文档和输出目录")
        outputs = et.convert_to_text(files, out)
        return {"outputs": [str(p) for p in outputs], "message": "已提取 %d 个文本文件" % len(outputs)}
    if action == "screenshot-ocr":
        shot = capture_screenshot()
        text = et.ocr_image_file(shot)
        return {"outputs": [str(shot)], "message": "识别完成，共 %d 个字符" % len(text), "text": text}
    raise RuntimeError("未知功能：%s" % action)


def reveal(path):
    p = str(path)
    if not os.path.exists(p):
        raise RuntimeError("文件不存在：%s" % p)
    if Path(p).is_dir():
        os.startfile(p)
    else:
        subprocess.Popen(["explorer.exe", "/select,", p])
    return {"ok": True}


def copy_text(text):
    """Copy Unicode text using the Windows clipboard directly.

    A destroyed Tk root loses ownership of the clipboard on Windows, so the
    earlier clipboard_append/root.destroy approach reported success while
    leaving the clipboard empty.
    """
    import ctypes
    from ctypes import wintypes
    data = (str(text) + "\0").encode("utf-16-le")
    user32 = ctypes.WinDLL("user32", use_last_error=True)
    kernel32 = ctypes.WinDLL("kernel32", use_last_error=True)
    user32.OpenClipboard.argtypes = [wintypes.HWND]
    user32.OpenClipboard.restype = wintypes.BOOL
    user32.EmptyClipboard.restype = wintypes.BOOL
    user32.CloseClipboard.restype = wintypes.BOOL
    user32.SetClipboardData.argtypes = [wintypes.UINT, ctypes.c_void_p]
    user32.SetClipboardData.restype = ctypes.c_void_p
    kernel32.GlobalAlloc.argtypes = [wintypes.UINT, ctypes.c_size_t]
    kernel32.GlobalAlloc.restype = ctypes.c_void_p
    kernel32.GlobalLock.argtypes = [ctypes.c_void_p]
    kernel32.GlobalLock.restype = ctypes.c_void_p
    kernel32.GlobalUnlock.argtypes = [ctypes.c_void_p]
    kernel32.GlobalUnlock.restype = wintypes.BOOL
    for _ in range(30):
        if user32.OpenClipboard(None):
            break
        time.sleep(0.05)
    else:
        raise RuntimeError("剪贴板被其他程序占用，请稍后重试")
    try:
        user32.EmptyClipboard()
        handle = kernel32.GlobalAlloc(0x0002, len(data))
        if not handle:
            raise RuntimeError("无法分配剪贴板内存")
        ptr = kernel32.GlobalLock(handle)
        if not ptr:
            raise RuntimeError("无法锁定剪贴板内存")
        ctypes.memmove(ptr, data, len(data))
        kernel32.GlobalUnlock(handle)
        if not user32.SetClipboardData(13, handle):
            raise ctypes.WinError(ctypes.get_last_error())
    finally:
        user32.CloseClipboard()
    return {"ok": True, "chars": len(str(text))}


def _recents_xml():
    local = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
    return Path(local) / "ONLYOFFICE" / "DesktopEditors" / "data" / "recents.xml"


def current_document(req):
    """Resolve the currently open document using ONLYOFFICE's recent-file list.

    The plugin exposes Asc.plugin.info.documentTitle (a file name) but no path.
    Opening a file registers it at the top of recents.xml; matching the basename
    gives the dialog a sensible one-click default without an extra native picker.
    """
    title = str(req.get("title") or "").strip().lstrip("*").strip()
    if not title:
        return {"ok": True, "path": "", "dir": ""}
    base = os.path.basename(title.replace("\\", "/")).casefold()
    try:
        tree = ET.parse(_recents_xml())
        for node in tree.getroot().findall("file"):
            p = node.get("path") or ""
            if p and os.path.basename(p).casefold() == base and os.path.isfile(p):
                et.log("current-document resolved title=%r -> %s" % (title, p))
                return {"ok": True, "path": p, "dir": os.path.dirname(p)}
    except Exception as exc:
        et.log("current-document lookup FAIL: %s" % str(exc)[:300])
    # Newly created documents (工作簿1.xlsx / 演示文稿1.pptx) are not guaranteed
    # to be in recents.xml yet. The editor keeps a live recovery copy under
    # data/recover/DE_<id>/<basename>; match the tab title there, newest first.
    recover_candidates = []
    try:
        for d in (_recents_xml().parent / "recover").iterdir():
            candidate = d / title.replace("\\", "/").split("/")[-1]
            if candidate.is_file():
                recover_candidates.append((candidate.stat().st_mtime, str(candidate)))
    except Exception as exc:
        et.log("current-document recover lookup FAIL: %s" % str(exc)[:300])
    if recover_candidates:
        recover_candidates.sort(reverse=True)
        p = recover_candidates[0][1]
        et.log("current-document resolved (recover) title=%r -> %s" % (title, p))
        return {"ok": True, "path": p, "dir": os.path.dirname(p)}
    return {"ok": True, "path": "", "dir": ""}


class Handler(BaseHTTPRequestHandler):
    server_version = "OOTools/1.0"

    def log_message(self, fmt, *args):
        try:
            et.log("http " + (fmt % args))
        except Exception:
            pass

    def _cors(self):
        origin = self.headers.get("Origin", "")
        if origin:
            self.send_header("Access-Control-Allow-Origin", origin)
        self.send_header("Access-Control-Allow-Headers", "Content-Type, X-OO-Tools")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Private-Network", "true")
        self.send_header("Vary", "Origin")

    def _allowed_host(self):
        """Accept only the loopback authority this service is listening on.

        DNS rebinding reaches a loopback port through an attacker-controlled
        name. The browser then sends that name in Host even though the socket
        is local. Require exactly one Host header with an allowed loopback name
        and the actual listening port (omitted only for the HTTP default port
        80). Reject ambiguous forms rather than guessing. This is defense in
        depth alongside the Origin check and runtime token.
        """
        values = self.headers.get_all("Host") or []
        if len(values) != 1:
            return False
        host = values[0].strip().lower()
        if not host or any(ch.isspace() for ch in host):
            return False
        expected_port = str(self.server.server_address[1])
        if host.startswith("["):
            end = host.find("]")
            if end < 0:
                return False
            name = host[1:end]
            suffix = host[end + 1:]
            if name != "::1":
                return False
            if not suffix:
                port = ""
            elif suffix.startswith(":"):
                port = suffix[1:]
            else:
                return False
        else:
            if host.count(":") > 1:
                return False
            if ":" in host:
                name, port = host.rsplit(":", 1)
            else:
                name, port = host, ""
            if name not in ("127.0.0.1", "localhost"):
                return False
        if not port:
            return expected_port == "80" and not host.endswith(":")
        return port == expected_port

    def _reject_host(self):
        # Deliberately bare: no CORS headers and no hostname details are echoed.
        self.send_response(403)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_OPTIONS(self):
        if not self._allowed_host():
            self._reject_host()
            return
        if not self._allowed_origin():
            self.send_response(403)
            self.end_headers()
            return
        self.send_response(204)
        self._cors()
        self.end_headers()

    def _allowed_origin(self):
        origin = self.headers.get("Origin", "")
        if origin in ("", "null"):
            return True
        # Chromium/CEF file-backed pages (ONLYOFFICE editor + its local file:// iframes).
        # HTTP loopback pages are intentionally not allowed: the desktop UI is file-backed.
        return origin.lower().startswith("file://")

    def _authorized(self):
        provided = self.headers.get(API_HEADER) or ""
        if not API_TOKEN:
            return False
        return hmac.compare_digest(provided.encode("utf-8"), API_TOKEN.encode("ascii"))

    def _send(self, code, obj):
        body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self._cors()
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self._allowed_host():
            self._reject_host()
            return
        if not self._allowed_origin():
            self._send(403, {"ok": False, "error": "origin"})
            return
        if not self._authorized():
            self._send(403, {"ok": False, "error": "unauthorized"})
            return
        if self.path.split("?")[0] == "/api/health":
            self._send(200, {"ok": True, "service": "onlyoffice-extra-tools", "version": 1})
            return
        self._send(404, {"ok": False, "error": "not found"})

    def do_POST(self):
        if not self._allowed_host():
            self._reject_host()
            return
        if not self._allowed_origin():
            self._send(403, {"ok": False, "error": "origin"})
            return
        if not self._authorized():
            self._send(403, {"ok": False, "error": "unauthorized"})
            return
        try:
            n = int(self.headers.get("Content-Length") or 0)
            req = json.loads(self.rfile.read(n).decode("utf-8") or "{}")
        except Exception as exc:
            self._send(400, {"ok": False, "error": "bad request: %s" % exc})
            return
        path = self.path.split("?")[0]
        try:
            if path == "/api/pick":
                self._send(200, pick_dialog(req))
            elif path == "/api/run":
                result = run_action(req)
                result["ok"] = True
                self._send(200, result)
            elif path == "/api/reveal":
                self._send(200, reveal(req.get("path", "")))
            elif path == "/api/copy":
                self._send(200, copy_text(req.get("text", "")))
            elif path == "/api/current":
                self._send(200, current_document(req))
            else:
                self._send(404, {"ok": False, "error": "not found"})
        except Exception as exc:
            et.log("server FAIL %s: %s" % (path, str(exc).replace("\n", " | ")[:800]))
            self._send(200, {"ok": False, "error": str(exc)})


class Server(ThreadingHTTPServer):
    # On Windows SO_REUSEADDR lets a second process steal/half-bind the same port.
    # A single backend must own the port; the launcher tolerates "already running".
    allow_reuse_address = False
    daemon_threads = True


def main():
    global _tk_root, API_TOKEN
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=DEFAULT_PORT)
    ap.add_argument("--token-file", type=Path, default=TOKEN_FILE)
    args = ap.parse_args()
    _dpi_aware()
    API_TOKEN = load_token(args.token_file)
    if not API_TOKEN:
        et.log("server refusing to start: missing or invalid token file %s" % args.token_file)
        return 2
    et.log("server starting on %s:%d" % (HOST, args.port))
    try:
        srv = Server((HOST, args.port), Handler)
    except OSError as exc:
        et.log("server already running or bind failed: %s" % exc)
        return 0
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        srv.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
