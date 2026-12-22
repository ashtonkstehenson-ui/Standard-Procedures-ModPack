@echo off
setlocal DisableDelayedExpansion
if not exist "%~dp0Play.exe" (
    echo Play.exe is missing. Extract the whole Cash Run Map Pack ZIP to a new folder outside Steam.
    if "%~1"=="" pause
    exit /b 1
)
echo Checking Field Kit, Double Stitch, Defusal, Gun Game, Cash Run, Bank Raid and all seven maps...
echo First setup prepares the wardrobe in a separate game copy. Keep Steam open.
"%~dp0Play.exe" %*
if not "%errorlevel%"=="0" (
    echo Could not start Cash Run Map Pack. See README.md for help.
    if "%~1"=="" pause
    exit /b 1
)
if /i "%~1"=="--prepare-only" echo Verified. Run Play Cash Run.cmd to play.
exit /b 0
