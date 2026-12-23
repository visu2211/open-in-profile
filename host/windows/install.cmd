@echo off
setlocal DisableDelayedExpansion
rem Explorer-friendly launcher for the readable PowerShell installer.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0install.ps1"
set "exitCode=%errorlevel%"
if not "%exitCode%"=="0" (
  echo.
  echo Installation failed. See the message above for details.
  pause
  exit /b %exitCode%
)
echo.
echo Installation completed. Close Chrome completely, then press any key to close this window.
pause >nul
exit /b %exitCode%
