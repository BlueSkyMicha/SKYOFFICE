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
rem Provision the per-deployment local-tools token on first run.  The release
rem archives deliberately do not contain api-token.txt / oo_extra_token.js;
rem the installer runs the same script after copying files.
if not exist "%APP%\extra-tools\api-token.txt" (
    "%APP%\extra-tools\python\python.exe" "%APP%\extra-tools\provision_token.py" >nul 2>nul
)
if not exist "%APP%\editors\web-apps\apps\api\documents\oo_extra_token.js" (
    "%APP%\extra-tools\python\python.exe" "%APP%\extra-tools\provision_token.py" >nul 2>nul
)
rem editors.exe resolves extra-tools\python-path.txt against its current directory.
pushd "%APP%"
start "" "%APP%\DesktopEditors.exe" %*
popd
endlocal
