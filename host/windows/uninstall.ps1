[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$HostName = 'com.openinprofile.host'
$InstallDir = Join-Path $env:LOCALAPPDATA 'OpenInProfileHelper'
$RegistryPath = "HKCU:\Software\Google\Chrome\NativeMessagingHosts\$HostName"

# Remove only this helper's per-user Chrome registration.
Write-Host "Removing native messaging host registration from Chrome..."
Write-Host "  Registry key: $RegistryPath"
if (Test-Path -LiteralPath $RegistryPath) {
    Remove-Item -LiteralPath $RegistryPath -Force
} else {
    Write-Host "  Registration was not present."
}
Write-Host ""

# Remove the helper files from the user profile.
Write-Host "Removing helper files from: $InstallDir"
if (Test-Path -LiteralPath $InstallDir) {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force
} else {
    Write-Host "  Helper files were not present."
}

# Show the final cleanup step.
Write-Host ""
Write-Host "Done."
Write-Host ""

# Optional final cleanup:
Write-Host "Remove the extension itself from chrome://extensions if you no longer want it."
