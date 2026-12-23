# Native messaging host for Open Tab in Profile on Windows.
# Communicates only through Chrome-provided stdin/stdout streams.

$ErrorActionPreference = 'Stop'
$ChromeUserDataDir = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'
$LocalStatePath = Join-Path $ChromeUserDataDir 'Local State'
$MaxAvatarBytes = 300000
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Read-Exactly {
    param([System.IO.Stream]$Stream, [int]$Count)
    $buffer = New-Object byte[] $Count
    $offset = 0
    while ($offset -lt $Count) {
        $read = $Stream.Read($buffer, $offset, $Count - $offset)
        if ($read -eq 0) {
            if ($offset -eq 0) { return $null }
            throw 'Unexpected end of native messaging input.'
        }
        $offset += $read
    }
    return ,$buffer
}

function Read-NativeMessage {
    param([System.IO.Stream]$Stream)
    $lengthBytes = Read-Exactly -Stream $Stream -Count 4
    if ($null -eq $lengthBytes) { return $null }
    $length = [System.BitConverter]::ToUInt32($lengthBytes, 0)
    if ($length -gt 67108864) { throw 'Native message is too large.' }
    $payload = Read-Exactly -Stream $Stream -Count ([int]$length)
    return ($Utf8.GetString($payload) | ConvertFrom-Json)
}

function Write-NativeMessage {
    param([System.IO.Stream]$Stream, $Message)
    $payload = $Utf8.GetBytes(($Message | ConvertTo-Json -Compress -Depth 8))
    $Stream.Write([System.BitConverter]::GetBytes([uint32]$payload.Length), 0, 4)
    $Stream.Write($payload, 0, $payload.Length)
    $Stream.Flush()
}

function Get-LocalState {
    if (-not (Test-Path -LiteralPath $LocalStatePath -PathType Leaf)) {
        throw "Couldn't find Chrome's Local State file. Is Google Chrome installed for this user?"
    }
    $content = [System.IO.File]::ReadAllText($LocalStatePath, [System.Text.Encoding]::UTF8)
    return $content | ConvertFrom-Json
}

function Get-Avatar {
    param([string]$DirName, $Info)
    $filename = [string]$Info.gaia_picture_file_name
    if ([string]::IsNullOrWhiteSpace($filename)) { return $null }
    $path = Join-Path (Join-Path $ChromeUserDataDir $DirName) $filename
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    try {
        $data = [System.IO.File]::ReadAllBytes($path)
        if ($data.Length -gt $MaxAvatarBytes) { return $null }
        $extension = [System.IO.Path]::GetExtension($filename).ToLowerInvariant()
        $mime = 'image/png'
        if ($extension -in '.jpg', '.jpeg') { $mime = 'image/jpeg' }
        return @{ avatar_b64 = [System.Convert]::ToBase64String($data); avatar_mime = $mime }
    } catch { return $null }
}

function Get-Profiles {
    try {
        $state = Get-LocalState
        $profiles = @()
        if ($null -ne $state.profile.info_cache) {
            foreach ($property in $state.profile.info_cache.PSObject.Properties) {
                $dirName = $property.Name
                $info = $property.Value

                if ($info.shortcut_name) {
                    $name = [string]$info.shortcut_name
                } elseif ($info.name) {
                    $name = [string]$info.name
                } else {
                    $name = $dirName
                }

                $entry = [ordered]@{ dir = $dirName; name = $name; email = [string]$info.user_name }
                $avatar = Get-Avatar -DirName $dirName -Info $info
                if ($null -ne $avatar) {
                    $entry.avatar_b64 = $avatar.avatar_b64
                    $entry.avatar_mime = $avatar.avatar_mime
                }
                $profiles += [pscustomobject]$entry
            }
        }
        return @{ ok = $true; profiles = @($profiles | Sort-Object -Property name) }
    } catch {
        return @{ ok = $false; error = "Couldn't read Chrome's Local State file: $($_.Exception.Message)" }
    }
}

function Find-ChromeExecutable {
    $keys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe'
    )
    foreach ($key in $keys) {
        try {
            $candidate = (Get-ItemProperty -LiteralPath $key -ErrorAction Stop).'(default)'
            if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { return $candidate }
        } catch { }
    }
    $candidates = @((Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe'), (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'))
    if (${env:ProgramFiles(x86)}) { $candidates += Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe' }
    foreach ($candidate in $candidates) { if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate } }
    return $null
}

function Quote-CommandLineArgument {
    param([string]$Value)
    if ($Value -notmatch '[\s"]') { return $Value }
    return '"' + ($Value -replace '(\\*)"', '$1$1\"' -replace '(\\*)$', '$1$1') + '"'
}

function Open-Tabs {
    param([string]$ProfileDir, [bool]$Incognito, $Urls)

    $urlList = @($Urls | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) })
    if ($urlList.Count -eq 0) {
        return @{ ok = $false; error = 'No URLs given.' }
    }

    try {
        if ($Incognito) {
            $target = '--incognito'
        } elseif ($ProfileDir) {
            # Chrome silently creates a new profile for an unknown directory name.
            $state = Get-LocalState
            $knownDirs = @($state.profile.info_cache.PSObject.Properties | ForEach-Object { $_.Name })
            if ($knownDirs -notcontains $ProfileDir) {
                return @{ ok = $false; error = "Unknown Chrome profile: $ProfileDir" }
            }
            $target = "--profile-directory=$ProfileDir"
        } else {
            return @{ ok = $false; error = 'No target profile or incognito flag given.' }
        }

        $chrome = Find-ChromeExecutable
        if (-not $chrome) {
            return @{ ok = $false; error = "Couldn't find chrome.exe." }
        }

        $quoted = @($target) + $urlList | ForEach-Object { Quote-CommandLineArgument ([string]$_) }
        $startInfo = New-Object System.Diagnostics.ProcessStartInfo
        $startInfo.FileName = $chrome
        $startInfo.Arguments = $quoted -join ' '
        $startInfo.UseShellExecute = $false
        [void][System.Diagnostics.Process]::Start($startInfo)
        return @{ ok = $true }
    } catch {
        return @{ ok = $false; error = $_.Exception.Message }
    }
}

$inputStream = [Console]::OpenStandardInput()
$outputStream = [Console]::OpenStandardOutput()
while ($true) {
    try {
        $message = Read-NativeMessage -Stream $inputStream
        if ($null -eq $message) { break }
        switch ([string]$message.action) {
            'list_profiles' { $response = Get-Profiles }
            'open_tabs' { $response = Open-Tabs -ProfileDir $message.profile -Incognito ([bool]$message.incognito) -Urls $message.urls }
            default { $response = @{ ok = $false; error = "Unknown action: $($message.action)" } }
        }
        Write-NativeMessage -Stream $outputStream -Message $response
    } catch {
        try { Write-NativeMessage -Stream $outputStream -Message @{ ok = $false; error = "Malformed message: $($_.Exception.Message)" } } catch { }
        break
    }
}
