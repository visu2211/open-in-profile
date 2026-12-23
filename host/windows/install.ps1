[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$HostName = 'com.openinprofile.host'
$DevExtensionId = 'ofloobakmehbbemacfiiljgofelkpfik'
$StoreExtensionId = 'ghlooolfgfmophmhdidhpdgdfemibaab'
$SourceDir = $PSScriptRoot
$InstallDir = Join-Path $env:LOCALAPPDATA 'OpenInProfileHelper'
$ManifestPath = Join-Path $InstallDir "$HostName.json"
$RegistryPath = "HKCU:\Software\Google\Chrome\NativeMessagingHosts\$HostName"

# Verify the source files before modifying the user's local installation.
foreach ($file in @('open_in_profile_host.cmd', 'open_in_profile_host.ps1')) {
    if (-not (Test-Path -LiteralPath (Join-Path $SourceDir $file) -PathType Leaf)) {
        throw "Missing installer file: $file"
    }
}

# Copy Files
Write-Host "Installing helper to: $InstallDir"
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -LiteralPath (Join-Path $SourceDir 'open_in_profile_host.cmd') -Destination $InstallDir -Force
Copy-Item -LiteralPath (Join-Path $SourceDir 'open_in_profile_host.ps1') -Destination $InstallDir -Force
Write-Host ""

# Register the native messaging host.
$hostPath = Join-Path $InstallDir 'open_in_profile_host.cmd'
Write-Host 'Registering native messaging host with Chrome...'
Write-Host "  Registry key: $RegistryPath"
Write-Host "  Manifest:     $ManifestPath"

# Create the native-host manifest.
$manifest = [ordered]@{
    name = $HostName
    description = 'Open Tab in Profile companion helper'
    path = $hostPath
    type = 'stdio'
    allowed_origins = @(
        "chrome-extension://$DevExtensionId/",
        "chrome-extension://$StoreExtensionId/"
    )
}
[System.IO.File]::WriteAllText($ManifestPath, ($manifest | ConvertTo-Json -Depth 4), (New-Object System.Text.UTF8Encoding($false)))

# Register the manifest in the per-user registry key Chrome reads.
New-Item -Path $RegistryPath -Force | Out-Null
Set-ItemProperty -LiteralPath $RegistryPath -Name '(default)' -Value $ManifestPath

# Show the next steps after installation.
Write-Host ""
Write-Host "Done."
Write-Host ""

# Next steps in Chrome:
Write-Host @"
Now, in Chrome:
  1. Install Open Tab in Profile from the Chrome Web Store (or load the extension folder unpacked for local development).
  2. Quit Chrome completely and reopen it so it picks up the native host.

This helper now accepts connections from either:
  Local dev build:        $DevExtensionId
  Chrome Web Store build: $StoreExtensionId
"@
