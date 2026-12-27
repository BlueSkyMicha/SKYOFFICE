#!/usr/bin/env python3
"""Other Tools: a tiny companion GUI for ONLYOFFICE (output utilities).

Standalone: it does not require modifying the ONLYOFFICE runtime. Office -> PDF
uses the locally installed office-suite COM automation; image/PDF utilities use
Pillow/pypdf.
"""
import datetime
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

try:
    from PIL import Image, ImageOps
    from pypdf import PdfReader, PdfWriter
except Exception as exc:  # pragma: no cover
    Image = None
    PdfReader = None
    _IMPORT_ERROR = exc

ROOT = Path(__file__).resolve().parent.parent
LOG = ROOT / "logs" / "extra-tools.log"
PS1 = Path(__file__).resolve().parent / "office_export.ps1"
OCR_PS1 = Path(__file__).resolve().parent / "ocr_win.ps1"
RENDER_PS1 = Path(__file__).resolve().parent / "pdf_render.ps1"


def _powershell_exe():
    exe = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32" / "WindowsPowerShell" / "v1.0" / "powershell.exe"
    return str(exe) if exe.exists() else "powershell.exe"


def _win_no_window():
    return 0x08000000 if os.name == "nt" else 0


def log(message):
    LOG.parent.mkdir(parents=True, exist_ok=True)
    line = "[%s] %s" % (datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S"), message)
    with LOG.open("a", encoding="utf-8") as fh:
        fh.write(line + "\n")
    print(line)


def unique_path(path):
    path = Path(path)
    if not path.exists():
        return path
    for i in range(2, 1000):
        cand = path.with_name("%s (%d)%s" % (path.stem, i, path.suffix))
        if not cand.exists():
            return cand
    return path


def export_pdf(sources, out_dir):
    """Convert Office documents to PDF via WPS COM (one PDF per source)."""
    if not PS1.exists():
        raise RuntimeError("缺少转换脚本：%s" % PS1)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    made = []
    for source in sources:
        source = Path(source)
        ext = source.suffix.lower()
        if ext == ".pdf":
            target = unique_path(out_dir / source.name)
            if source.resolve() == target.resolve():
                log("export-pdf skip (same file): %s" % source)
                made.append(source)
                continue
            import shutil
            shutil.copy2(source, target)
            made.append(target)
            continue
        target = unique_path(out_dir / (source.stem + ".pdf"))
        log("export-pdf start: %s -> %s" % (source, target))
        cmd = [_powershell_exe(), "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(PS1),
               "-Source", str(source), "-Output", str(target)]
        flags = 0x08000000 if os.name == "nt" else 0
        proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8",
                              errors="replace", creationflags=flags)
        if proc.returncode != 0 or not target.exists() or target.stat().st_size == 0:
            err = (proc.stderr or proc.stdout or "").strip().replace("\n", " | ")
            log("export-pdf FAIL: %s rc=%s %s" % (source, proc.returncode, err[:500]))
            raise RuntimeError("转换失败：%s\n%s" % (source.name, err[:500]))
        log("export-pdf OK: %s size=%d" % (target, target.stat().st_size))
        made.append(target)
    return made


def _flatten_image(image):
    image = ImageOps.exif_transpose(image)
    if image.mode in ("RGBA", "LA") or (image.mode == "P" and "transparency" in image.info):
        rgba = image.convert("RGBA")
        bg = Image.new("RGB", rgba.size, (255, 255, 255))
        bg.paste(rgba, mask=rgba.split()[-1])
        return bg
    return image.convert("RGB")


def images_to_pdf(images, output):
    """Multi images -> one PDF, one page per image (white background, EXIF rotation honoured)."""
    if Image is None:
        raise RuntimeError("Pillow 不可用：%s" % _IMPORT_ERROR)
    pages = [_flatten_image(Image.open(p)) for p in images]
    if not pages:
        raise RuntimeError("没有选择图片")
    output = unique_path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    log("images-to-pdf start: %d images -> %s" % (len(pages), output))
    pages[0].save(output, "PDF", save_all=True, append_images=pages[1:], resolution=150.0)
    log("images-to-pdf OK: %s size=%d" % (output, output.stat().st_size))
    return output


def merge_pdfs(pdfs, output):
    if PdfReader is None:
        raise RuntimeError("pypdf 不可用：%s" % _IMPORT_ERROR)
    output = unique_path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    log("pdf-merge start: %d files -> %s" % (len(pdfs), output))
    writer = PdfWriter()
    for p in pdfs:
        reader = PdfReader(str(p))
        for page in reader.pages:
            writer.add_page(page)
    with output.open("wb") as fh:
        writer.write(fh)
    log("pdf-merge OK: %s size=%d" % (output, output.stat().st_size))
    return output


def split_pdf(pdf, out_dir):
    if PdfReader is None:
        raise RuntimeError("pypdf 不可用：%s" % _IMPORT_ERROR)
    pdf = Path(pdf)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    reader = PdfReader(str(pdf))
    log("pdf-split start: %s pages=%d -> %s" % (pdf, len(reader.pages), out_dir))
    made = []
    width = max(2, len(str(len(reader.pages))))
    for i, page in enumerate(reader.pages, 1):
        target = out_dir / ("%s_p%0*d.pdf" % (pdf.stem, width, i))
        writer = PdfWriter()
        writer.add_page(page)
        with target.open("wb") as fh:
            writer.write(fh)
        made.append(target)
    log("pdf-split OK: %d files in %s" % (len(made), out_dir))
    return made


def clean_ocr_text(text):
    """Windows OCR puts spaces between CJK glyphs; glue them while keeping Latin word spaces."""
    text = text.replace("\r\n", "\n").replace("\r", "\n").strip()
    cjk = r"\u3400-\u9fff\u3000-\u303f\uff00-\uffef"
    text = re.sub(r"(?<=[%s])[ \t]+(?=[%s])" % (cjk, cjk), "", text)
    text = re.sub(r"(?<=[%s])[ \t]+(?=[\u3400-\u9fff])" % cjk, "", text)
    return text


def ocr_image_file(image):
    """Recognise one image using the Windows.Media.Ocr engine (zh-Hans-CN, local)."""
    image = Path(image)
    if not OCR_PS1.exists():
        raise RuntimeError("缺少 OCR 脚本：%s" % OCR_PS1)
    log("ocr start: %s" % image)
    proc = subprocess.run([_powershell_exe(), "-NoProfile", "-ExecutionPolicy", "Bypass",
                           "-File", str(OCR_PS1), "-Image", str(image)],
                          capture_output=True, text=True, encoding="utf-8", errors="replace",
                          creationflags=_win_no_window())
    if proc.returncode != 0:
        err = (proc.stderr or proc.stdout or "").strip().replace("\n", " | ")
        log("ocr FAIL: %s %s" % (image, err[:400]))
        raise RuntimeError("OCR 失败：%s\n%s" % (image.name, err[:400]))
    text = clean_ocr_text(proc.stdout or "")
    log("ocr OK: %s chars=%d" % (image, len(text)))
    return text


def ocr_images(images):
    """OCR several images -> one text, one section per file."""
    chunks = []
    for i, image in enumerate(images, 1):
        text = ocr_image_file(image)
        chunks.append("===== %d. %s =====\n%s" % (i, Path(image).name, text))
    return "\n\n".join(chunks)


def pdf_to_images(pdf, out_dir, width=1240, long_image=False, stem=None):
    """Render pages to PNG with Windows.Data.Pdf (built into Windows; no extra dependency)."""
    pdf = Path(pdf)
    if not RENDER_PS1.exists():
        raise RuntimeError("缺少 PDF 渲染脚本：%s" % RENDER_PS1)
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    log("pdf-render start: %s -> %s (width=%d)" % (pdf, out_dir, width))
    proc = subprocess.run([_powershell_exe(), "-NoProfile", "-ExecutionPolicy", "Bypass",
                           "-File", str(RENDER_PS1), "-Pdf", str(pdf), "-OutDir", str(out_dir),
                           "-Width", str(width)],
                          capture_output=True, text=True, encoding="utf-8", errors="replace",
                          creationflags=_win_no_window())
    pages = [line[5:].strip() for line in (proc.stdout or "").splitlines()
             if line.startswith("PAGE ") and not line.startswith("PAGES ")]
    if proc.returncode != 0 or not pages:
        err = (proc.stderr or proc.stdout or "").strip().replace("\n", " | ")
        log("pdf-render FAIL: %s %s" % (pdf, err[:400]))
        raise RuntimeError("输出图片失败：%s\n%s" % (pdf.name, err[:400]))
    if long_image:
        rendered = [Image.open(p).convert("RGB") for p in pages]
        width_px = max(im.width for im in rendered)
        height = sum(im.height for im in rendered)
        joined = Image.new("RGB", (width_px, height), (255, 255, 255))
        y = 0
        for im in rendered:
            joined.paste(im, (0, y))
            y += im.height
        target = out_dir / ("%s_长图.png" % (stem or pdf.stem))
        joined.save(target)
        pages = [str(target)]
        log("pdf-long-image OK: %s size=%d" % (target, target.stat().st_size))
    log("pdf-render OK: %d images" % len(pages))
    return pages


def output_images(sources, out_dir, long_image=False, width=1240):
    """Office/PDF -> PNG pages (Office first goes through WPS COM -> PDF)."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    made = []
    for src in sources:
        src = Path(src)
        if src.suffix.lower() == ".pdf":
            pdf_path = src
        else:
            pdf_path = export_pdf([src], out_dir / "_pdf_intermediate")[0]
        pages = pdf_to_images(pdf_path, out_dir / (src.stem + "_图片"), width=width,
                              long_image=long_image, stem=src.stem)
        made.extend(pages)
    return made


def make_scan_pdf(images, output):
    """MVP scan effect: photos/images -> grayscale, autocontrast, slight grain -> one PDF."""
    if Image is None:
        raise RuntimeError("Pillow 不可用：%s" % _IMPORT_ERROR)
    from PIL import ImageEnhance
    output = unique_path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    pages = []
    for p in images:
        im = ImageOps.exif_transpose(Image.open(p)).convert("RGB")
        gray = ImageOps.autocontrast(ImageOps.grayscale(im), cutoff=1)
        gray = ImageEnhance.Contrast(gray).enhance(1.15)
        noise = Image.effect_noise(gray.size, 8)
        gray = Image.blend(gray, noise, 0.08)
        pages.append(gray.convert("RGB"))
    if not pages:
        raise RuntimeError("没有选择图片")
    log("scan-pdf start: %d images -> %s" % (len(pages), output))
    pages[0].save(output, "PDF", save_all=True, append_images=pages[1:], resolution=150.0)
    log("scan-pdf OK: %s size=%d" % (output, output.stat().st_size))
    return output


def convert_to_text(sources, out_dir):
    """MVP output conversion: docx/xlsx/pptx/pdf -> plain .txt files."""
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    made = []
    for src in sources:
        src = Path(src)
        ext = src.suffix.lower()
        if ext == ".docx":
            from docx import Document
            doc = Document(str(src))
            parts = [p.text for p in doc.paragraphs]
            for table in doc.tables:
                for row in table.rows:
                    parts.append("\t".join(cell.text for cell in row.cells))
            text = "\n".join(parts)
        elif ext in (".xlsx", ".xlsm"):
            import openpyxl
            wb = openpyxl.load_workbook(str(src), data_only=True, read_only=True)
            lines = []
            for ws in wb.worksheets:
                lines.append("===== %s =====" % ws.title)
                for row in ws.iter_rows(values_only=True):
                    if any(v is not None for v in row):
                        lines.append("\t".join("" if v is None else str(v) for v in row))
            wb.close()
            text = "\n".join(lines)
        elif ext == ".pptx":
            from pptx import Presentation
            pres = Presentation(str(src))
            lines = []
            for i, slide in enumerate(pres.slides, 1):
                lines.append("===== Slide %d =====" % i)
                for shape in slide.shapes:
                    if hasattr(shape, "text") and shape.text:
                        lines.append(shape.text)
            text = "\n".join(lines)
        elif ext == ".pdf":
            reader = PdfReader(str(src))
            text = "\n\n".join((page.extract_text() or "") for page in reader.pages)
        else:
            raise RuntimeError("输出转换暂不支持：%s" % ext)
        target = unique_path(out_dir / (src.stem + ".txt"))
        target.write_text(text, encoding="utf-8")
        log("convert-text OK: %s -> %s chars=%d" % (src, target, len(text)))
        made.append(target)
    return made


def run_cli(args):
    cmd = args[0].lower()
    if cmd == "exportpdf":
        dir_i = args.index("-o")
        out = args[dir_i + 1]
        files = args[1:dir_i]
        return export_pdf(files, out)
    if cmd == "img2pdf":
        return [images_to_pdf(args[2:], Path(args[1]))]
    if cmd == "merge":
        return [merge_pdfs(args[2:], Path(args[1]))]
    if cmd == "split":
        return split_pdf(args[1], args[2])
    if cmd == "images-out":
        return output_images([a for a in args[2:] if not a.startswith("--")], args[1], long_image="--long" in args)
    if cmd == "convert-text":
        return [str(p) for p in convert_to_text(args[2:], args[1])]
    if cmd == "scan-pdf":
        return [str(make_scan_pdf(args[2:], Path(args[1])))]
    if cmd == "ocr-image":
        return [ocr_image_file(args[1])]
    raise SystemExit("用法：extra_tools.py exportpdf <files...> -o <dir> | img2pdf <out.pdf> <images...> | merge <out.pdf> <pdfs...> | split <pdf> <outdir> | images-out <outdir> <files...> [--long] | convert-text <outdir> <files...> | scan-pdf <out.pdf> <images...> | ocr-image <image>")


def run_gui(initial_action=None):
    import tkinter as tk
    from tkinter import filedialog, messagebox, scrolledtext

    root = tk.Tk()
    root.title("其余功能 — ONLYOFFICE 工具箱")
    root.geometry("920x590")
    tk.Label(root, text="其余功能 · 工具箱（最小可行版）", font=("Microsoft YaHei UI", 14, "bold")).pack(anchor="w", padx=12, pady=(10, 2))
    tk.Label(root, justify="left", fg="#555", text=(
        "输出为 PDF / 输出为图片：Office 文档先经本机 WPS 转 PDF，再由 Windows 渲染为 PNG。\n"
        "图片转文字 / 截图取字：Windows 内置 OCR（zh-Hans-CN），结果可复制到剪贴板。\n"
        "输出转换：Word / 表格 / 演示 / PDF 提取为纯文本；生成扫描件：图片 → 灰度扫描风格 PDF。\n"
        "说明：全篇翻译、屏幕录制、AI 生成类功能暂未接入；其余原功能未改动。"
    )).pack(anchor="w", padx=12, pady=4)

    bar = tk.Frame(root)
    bar.pack(fill="x", padx=12, pady=4)
    bar2 = tk.Frame(root)
    bar2.pack(fill="x", padx=12, pady=2)
    status = tk.StringVar(value="就绪。日志：%s" % LOG)
    long_var = tk.BooleanVar(value=False)

    def act(fn):
        try:
            result = fn()
            msg = "完成：%s" % result
            status.set(msg)
            log("UI OK: " + msg[:300])
        except Exception as exc:
            err = str(exc)
            status.set("失败：" + err[:300])
            log("UI FAIL: " + err.replace("\n", " | ")[:800])
            messagebox.showerror("其余功能", err)

    def pick_pdf_out():
        files = filedialog.askopenfilenames(title="选择 Word / 表格 / 演示文件", filetypes=[
            ("Office 文档", "*.doc *.docx *.rtf *.odt *.xls *.xlsx *.csv *.ppt *.pptx *.dps *.pdf"),
            ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.askdirectory(title="选择 PDF 输出目录")
        if not out:
            return
        act(lambda: "\n".join(str(p) for p in export_pdf(files, out)))

    def pick_img_pdf():
        files = filedialog.askopenfilenames(title="选择图片（顺序即页面顺序）", filetypes=[
            ("图片", "*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff"), ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.asksaveasfilename(title="保存 PDF", defaultextension=".pdf", filetypes=[("PDF", "*.pdf")])
        if not out:
            return
        act(lambda: str(images_to_pdf(files, Path(out))))

    def pick_merge():
        files = filedialog.askopenfilenames(title="选择要合并的 PDF", filetypes=[("PDF", "*.pdf")])
        if not files:
            return
        out = filedialog.asksaveasfilename(title="保存合并后的 PDF", defaultextension=".pdf", filetypes=[("PDF", "*.pdf")])
        if not out:
            return
        act(lambda: str(merge_pdfs(files, Path(out))))

    def pick_split():
        src = filedialog.askopenfilename(title="选择要拆分的 PDF", filetypes=[("PDF", "*.pdf")])
        if not src:
            return
        out = filedialog.askdirectory(title="选择拆分输出目录")
        if not out:
            return
        act(lambda: "%d 个单页 PDF" % len(split_pdf(src, out)))

    def pick_images_out():
        files = filedialog.askopenfilenames(title="选择 Word / 表格 / 演示 / PDF", filetypes=[
            ("Office / PDF", "*.doc *.docx *.rtf *.odt *.xls *.xlsx *.csv *.ppt *.pptx *.dps *.pdf"),
            ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.askdirectory(title="选择图片输出目录")
        if not out:
            return
        act(lambda: "%d 张图片 -> %s" % (len(output_images(files, out, long_image=long_var.get())), out))

    def pick_ocr():
        files = filedialog.askopenfilenames(title="选择要识别文字的图片", filetypes=[
            ("图片", "*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff"), ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.asksaveasfilename(title="保存识别文字", defaultextension=".txt",
                                           initialfile=Path(files[0]).stem + "_OCR.txt",
                                           filetypes=[("文本", "*.txt")])
        if not out:
            return

        def run():
            text = ocr_images(files)
            Path(out).write_text(text, encoding="utf-8")
            root.clipboard_clear()
            root.clipboard_append(text)
            log("ocr-images OK: files=%d chars=%d -> %s" % (len(files), len(text), out))
            return "%s（%d 字，已复制到剪贴板）" % (out, len(text))
        act(run)

    def pick_scan():
        files = filedialog.askopenfilenames(title="选择照片 / 图片生成扫描风格 PDF", filetypes=[
            ("图片", "*.png *.jpg *.jpeg *.bmp *.webp *.tif *.tiff"), ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.asksaveasfilename(title="保存扫描风格 PDF", defaultextension=".pdf",
                                           initialfile=Path(files[0]).stem + "_扫描.pdf",
                                           filetypes=[("PDF", "*.pdf")])
        if not out:
            return
        act(lambda: str(make_scan_pdf(files, Path(out))))

    def pick_convert():
        files = filedialog.askopenfilenames(title="选择要提取文本的文档", filetypes=[
            ("Word / Excel / PPT / PDF", "*.docx *.xlsx *.xlsm *.pptx *.pdf"), ("所有文件", "*.*")])
        if not files:
            return
        out = filedialog.askdirectory(title="选择文本输出目录")
        if not out:
            return
        act(lambda: "\n".join(str(p) for p in convert_to_text(files, out)))

    def pick_screenshot():
        if Image is None:
            raise RuntimeError("Pillow 不可用：%s" % _IMPORT_ERROR)
        from PIL import ImageGrab
        root.withdraw()
        root.update()
        top = tk.Toplevel(root)
        top.overrideredirect(True)
        top.attributes("-topmost", True)
        top.attributes("-alpha", 0.28)
        sw, sh = root.winfo_screenwidth(), root.winfo_screenheight()
        top.geometry("%dx%d+0+0" % (sw, sh))
        cv = tk.Canvas(top, cursor="crosshair", bg="black", highlightthickness=0)
        cv.pack(fill="both", expand=True)
        cv.create_text(sw // 2, 28, text="拖拽选择要识别文字的区域（Esc 取消）",
                       fill="white", font=("Microsoft YaHei UI", 18))
        sel = {"x0": 0, "y0": 0, "x1": 0, "y1": 0, "rect": None, "done": False}

        def on_press(ev):
            sel["x0"], sel["y0"] = ev.x_root, ev.y_root
            sel["rect"] = cv.create_rectangle(ev.x, ev.y, ev.x, ev.y, outline="#ffcc00", width=3)

        def on_drag(ev):
            if sel["rect"] is not None:
                cv.coords(sel["rect"], sel["x0"], sel["y0"], ev.x_root, ev.y_root)
                sel["x1"], sel["y1"] = ev.x_root, ev.y_root

        def on_cancel(_ev=None):
            sel["done"] = True
            top.destroy()
            root.deiconify()
            status.set("截图取字已取消")

        def on_release(ev):
            if sel["done"]:
                return
            sel["x1"], sel["y1"] = ev.x_root, ev.y_root
            x0, x1 = sorted((sel["x0"], sel["x1"]))
            y0, y1 = sorted((sel["y0"], sel["y1"]))
            if x1 - x0 < 5 or y1 - y0 < 5:
                on_cancel()
                return
            sel["done"] = True
            top.destroy()
            root.update()
            time.sleep(0.18)

            def finish():
                try:
                    shot = LOG.parent / "screenshot_ocr.png"
                    shot.parent.mkdir(parents=True, exist_ok=True)
                    img = ImageGrab.grab(bbox=(x0, y0, x1, y1))
                    img.save(shot)
                    text = ocr_image_file(shot)
                    root.clipboard_clear()
                    root.clipboard_append(text)
                    log("screenshot-ocr OK: region=%d,%d,%d,%d chars=%d" % (x0, y0, x1, y1, len(text)))
                    status.set("截图取字完成：%d 字，已复制到剪贴板" % len(text))
                    messagebox.showinfo("截图取字", text[:4000] if text else "未识别到文字")
                except Exception as exc:
                    log("screenshot-ocr FAIL: " + str(exc).replace("\n", " | ")[:500])
                    messagebox.showerror("截图取字", str(exc))
                finally:
                    root.deiconify()

            root.after(80, finish)

        cv.bind("<ButtonPress-1>", on_press)
        cv.bind("<B1-Motion>", on_drag)
        cv.bind("<ButtonRelease-1>", on_release)
        cv.bind("<Escape>", on_cancel)
        top.focus_force()

    row1 = (("输出为 PDF", pick_pdf_out), ("输出为图片", pick_images_out),
            ("图片转文字", pick_ocr), ("截图取字", pick_screenshot), ("输出转换", pick_convert))
    row2 = (("生成扫描件", pick_scan), ("图片转 PDF", pick_img_pdf),
            ("PDF 合并", pick_merge), ("PDF 拆分（单页）", pick_split))
    for text, fn in row1:
        tk.Button(bar, text=text, width=16, height=2, command=fn).pack(side="left", padx=(0, 6))
    for text, fn in row2:
        tk.Button(bar2, text=text, width=16, height=2, command=fn).pack(side="left", padx=(0, 6))
    tk.Checkbutton(bar2, text="输出为图片时同时生成纵向长图", variable=long_var).pack(side="left", padx=6)

    box = scrolledtext.ScrolledText(root, height=14, state="disabled")
    box.pack(fill="both", expand=True, padx=12, pady=6)

    def refresh():
        try:
            text = LOG.read_text(encoding="utf-8") if LOG.exists() else ""
        except Exception:
            text = ""
        box.configure(state="normal")
        box.delete("1.0", "end")
        box.insert("end", text[-12000:])
        box.see("end")
        box.configure(state="disabled")
        root.after(1500, refresh)

    tk.Label(root, textvariable=status, anchor="w", fg="#444").pack(fill="x", padx=12, pady=(0, 8))
    refresh()
    if initial_action:
        mapping = {"export": pick_pdf_out, "images": pick_img_pdf, "merge": pick_merge, "split": pick_split,
                   "output-images": pick_images_out, "ocr-images": pick_ocr, "screenshot-ocr": pick_screenshot,
                   "convert-text": pick_convert, "scan-pdf": pick_scan}
        if initial_action in mapping:
            root.after(350, mapping[initial_action])
    root.mainloop()


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] in ("exportpdf", "img2pdf", "merge", "split", "images-out",
                                               "convert-text", "scan-pdf", "ocr-image"):
        try:
            for p in run_cli(sys.argv[1:]):
                print(p)
        except Exception as exc:
            log("CLI FAIL: " + str(exc).replace("\n", " | ")[:800])
            raise SystemExit(1)
    else:
        action = None
        args = sys.argv[1:]
        for i, value in enumerate(args):
            if value == "--action" and i + 1 < len(args):
                action = args[i + 1]
        run_gui(action)
