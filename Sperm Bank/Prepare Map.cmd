@echo off
setlocal
pushd "%~dp0" || exit /b 1
if exist ".venv\Scripts\python.exe" goto local
py -3.12 -B -X utf8 "tools\prepare.py" %*
if "%errorlevel%"=="3" goto ask
if errorlevel 1 goto failed
goto success

:local
".venv\Scripts\python.exe" -B -X utf8 "tools\prepare.py" %*
if "%errorlevel%"=="3" goto ask
if errorlevel 1 goto failed
goto success

:ask
echo.
echo Setup needs Python packages from PyPI for this one-time conversion.
echo The packages are listed in requirements.txt and go into .venv here.
choice /c YN /n /m "Download and install them in this folder? [Y/N] "
if not "%errorlevel%"=="1" goto cancel
if not exist ".venv\Scripts\python.exe" py -3.12 -m venv ".venv"
if not exist ".venv\Scripts\python.exe" goto failed
".venv\Scripts\python.exe" -m pip --disable-pip-version-check install --only-binary=:all: -r "requirements.txt"
if errorlevel 1 goto failed
".venv\Scripts\python.exe" -B -X utf8 "tools\prepare.py" %*
if errorlevel 1 goto failed

:success
echo Ready. Open Play Cash Run on Sperm Bank.cmd or Play Sperm Bank.cmd.
popd
pause
exit /b 0

:failed
echo Check README.md for the Python 3.12 and Workshop requirements.
popd
pause
exit /b 1

:cancel
echo Setup cancelled. No packages were requested.
popd
pause
exit /b 2
