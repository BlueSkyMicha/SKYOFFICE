r"""为 SKYOFFICE 关联的文档文件补齐按类型区分的资源管理器图标。

Windows 在“打开方式”选择未注册 exe 时会生成 <ext>_auto_file ProgID，但通常不写
DefaultIcon，资源管理器便回退到 exe 主图标（SKYOFFICE 应用图标）。本脚本为
doc/docx/xls/xlsx/ppt/pptx/pdf 的 auto_file ProgID 写入 DefaultIcon，指向
DesktopEditors.exe 内嵌的对应类型图标（索引与安装器 associations.ini 一致）。

只修改 HKCU\Software\Classes 下的 auto_file 键，不改 UserChoice / 默认打开程序，
可重复运行。默认自动查找当前用户安装目录或仓库 app\DesktopEditors 下的
DesktopEditors.exe；也可用 --runtime-dir 指定运行时目录。
"""
import argparse
import ctypes
import os
import sys
import winreg

# 与 package/inno/associations.ini 的 IconResource 一致
ICON_INDEX = {
    ".doc": 11,
    ".docx": 7,
    ".xls": 22,
    ".xlsx": 10,
    ".ppt": 1,
    ".pptx": 9,
    ".pdf": 5,
}


def find_default_exe(runtime_dir=None):
    candidates = []
    if runtime_dir:
        candidates.append(os.path.join(runtime_dir, "DesktopEditors.exe"))
    local = os.environ.get("LOCALAPPDATA", "")
    if local:
        candidates.append(os.path.join(local, "Programs", "SKYOFFICE", "DesktopEditors", "DesktopEditors.exe"))
    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    candidates.append(os.path.join(repo, "app", "DesktopEditors", "DesktopEditors.exe"))
    for c in candidates:
        if c and os.path.exists(c):
            return os.path.abspath(c)
    return ""


def parse_exe(command):
    command = (command or "").strip()
    if not command:
        return ""
    if command.startswith('"'):
        end = command.find('"', 1)
        if end > 1:
            return command[1:end]
    return command.split(" ", 1)[0]


def read_default(hkey, subkey):
    try:
        with winreg.OpenKey(hkey, subkey, 0, winreg.KEY_READ) as k:
            value, _ = winreg.QueryValueEx(k, "")
            return value
    except OSError:
        return None


def set_default(hkey, subkey, value):
    with winreg.CreateKeyEx(hkey, subkey, 0, winreg.KEY_SET_VALUE | winreg.KEY_READ) as k:
        winreg.SetValueEx(k, "", 0, winreg.REG_SZ, value)


def main():
    ap = argparse.ArgumentParser(description="Fix Explorer file icons for SKYOFFICE document types")
    ap.add_argument("--runtime-dir", default=None, help="DesktopEditors runtime directory")
    args = ap.parse_args()

    default_exe = find_default_exe(args.runtime_dir)
    if not default_exe:
        print("ERROR: DesktopEditors.exe not found; pass --runtime-dir", file=sys.stderr)
        return 1

    hkcu = winreg.HKEY_CURRENT_USER
    for ext, idx in ICON_INDEX.items():
        prog = ext.lstrip(".") + "_auto_file"
        base = "Software\\Classes\\" + prog
        cmd_key = base + "\\shell\\open\\command"
        cmd = read_default(hkcu, cmd_key)
        exe = parse_exe(cmd) if cmd else ""
        if not exe or not os.path.exists(exe) or os.path.basename(exe).lower() != "desktopeditors.exe":
            exe = default_exe
        if not cmd:
            set_default(hkcu, cmd_key, '"%s" "%%1"' % exe)
        icon = '"%s",%d' % (exe, idx) if " " in exe else "%s,%d" % (exe, idx)
        set_default(hkcu, base + "\\DefaultIcon", icon)
        print("OK   %-5s %-16s -> %s" % (ext, prog, icon))

    ctypes.windll.shell32.SHChangeNotify(0x08000000, 0x1000, None, None)
    return 0


if __name__ == "__main__":
    sys.exit(main())
