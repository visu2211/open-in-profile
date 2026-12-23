@echo off
setlocal DisableDelayedExpansion
rem Explorer-friendly launcher for the readable PowerShell uninstaller.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0uninstall.ps1"
set "exitCode=%errorlevel%"
if not "%exitCode%"=="0" (
  echo.
  echo Removal failed. See the message above for details.
  pause
  exit /b %exitCode%
)
echo.
echo Removal completed. Press any key to close this window.
pause >nul
exit /b %exitCode%
