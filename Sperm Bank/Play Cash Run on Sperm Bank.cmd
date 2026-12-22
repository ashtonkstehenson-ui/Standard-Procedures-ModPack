@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch.ps1" -CashRun %*
if errorlevel 1 (
    if /i not "%~1"=="-PrepareOnly" pause
    exit /b 1
)
exit /b 0
