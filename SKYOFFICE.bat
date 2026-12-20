@echo off
setlocal
rem SKYOFFICE portable launcher.
rem Keep this file in the same folder as app\ and start the app from here.
set "APP=%~dp0app\DesktopEditors"
if not exist "%APP%\DesktopEditors.exe" (
    echo [SKYOFFICE] app\DesktopEditors\DesktopEditors.exe not found.
    echo Please extract the whole archive and keep the folder layout unchanged.
    pause
    exit /b 1
)
if not exist "%APP%\extra-tools\python\pythonw.exe" (
    echo [SKYOFFICE] Bundled Python runtime is missing: app\DesktopEditors\extra-tools\python\pythonw.exe
    echo Please extract the whole archive again.
    pause
    exit /b 1
)
rem editors.exe resolves extra-tools\python-path.txt against its current directory.
pushd "%APP%"
start "" "%APP%\DesktopEditors.exe" %*
popd
endlocal
