@echo off
setlocal

cd /d "%~dp0"
echo [DEBUG] work dir: %CD%

set "PS1=%~dp0screenshot.ps1"
if not exist "%PS1%" set "PS1=%~dp0screenshort.ps1"

if not exist "%PS1%" (
    echo [ERROR] screenshot.ps1 / screenshort.ps1 が見つかりません。
    pause
    exit /b 1
)

echo [DEBUG] script path: %PS1%

powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%PS1%"
set "EC=%ERRORLEVEL%"

if not "%EC%"=="0" (
    echo.
    echo [ERROR] PowerShell が終了コード %EC% を返しました。
    pause
)

exit /b %EC%
