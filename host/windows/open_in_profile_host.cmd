@echo off
setlocal DisableDelayedExpansion
rem Native messaging launcher: Chrome starts this file, PowerShell inherits stdin/stdout.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0open_in_profile_host.ps1"
exit /b %errorlevel%
