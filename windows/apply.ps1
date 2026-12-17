<#
.SYNOPSIS
    GTAOnlineLinux Windows helper: applies the same setup used by Legacy.py or Enhanced.py.

.DESCRIPTION
    Writes the same startup.meta session file as the matching Linux script and
    blocks the edition's BattlEye hostnames in the Windows hosts file, so a
    Windows player can join a session hosted by a Linux player using this
    project.

    Why this is needed on Windows: GTA Online groups sessions by the ID inside
    startup.meta, and the Linux player has to use this file to avoid BattlEye
    kicks. A Windows friend must have the byte-identical startup.meta to end up
    in the same session, and must block the same BattlEye hostnames so
    BattlEye does not separate/kick them from the Linux player's session.

.PARAMETER Edition
    Which game edition to configure: Legacy or Enhanced. If omitted, it is
    auto-detected when only one edition is installed.

.PARAMETER GamePath
    Optional path to the game's install folder (the folder containing x64).
    Auto-detected from Steam when omitted.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\apply.ps1 -Edition Legacy

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\apply.ps1 -Edition Enhanced
#>

param(
    [string]$Edition = '',
    [string]$GamePath = '',
    [switch]$Elevated
)

$ErrorActionPreference = 'Stop'

# Capture this script's own text/path. When the README one-liner runs the script
# from a scriptblock instead of a file, $PSCommandPath is empty, so we need the
# text to write a temporary file when self-elevating via UAC.
$LocalScriptPath = $MyInvocation.MyCommand.Path
$ScriptText = $null
if ($LocalScriptPath -and (Test-Path -LiteralPath $LocalScriptPath)) {
    $ScriptText = [IO.File]::ReadAllText($LocalScriptPath)
} else {
    try {
        if ($MyInvocation.MyCommand.ScriptBlock) {
            $ScriptText = $MyInvocation.MyCommand.ScriptBlock.ToString()
        }
    } catch { }
    if (-not $ScriptText) { $ScriptText = $MyInvocation.MyCommand.ToString() }
}

# Exact bytes written by Legacy.py / Enhanced.py metaContent (UTF-8, LF line endings).
$Editions = @{
    Legacy = @{
        Folder = 'Grand Theft Auto V'
        MetaSha256 = '2a09d26206abb3be25f428e79c318bc682c2bfcf5c729f3e1e479816eba4f140'
        MetaBase64 = 'PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCEtLUdUQU9ubGluZUxpbnV4LS0+CjxDRGF0YUZpbGVNZ3JfX0NvbnRlbnRzT2ZEYXRhRmlsZVhtbD4KCTxkaXNhYmxlZEZpbGVzIC8+Cgk8aW5jbHVkZWRYbWxGaWxlcyBpdGVtVHlwZT0iQ0RhdGFGaWxlTWdyX19EYXRhRmlsZUFycmF5IiAvPgoJPGluY2x1ZGVkRGF0YUZpbGVzIC8+Cgk8ZGF0YUZpbGVzIGl0ZW1UeXBlPSJDRGF0YUZpbGVNZ3JfX0RhdGFGaWxlIj4KCSAgPEl0ZW0+CgkgICA8ZmlsZW5hbWU+cGxhdGZvcm06L2RhdGEvY2RpbWFnZXMvc2NhbGVmb3JtX3BsYXRmb3JtX3BjLnJwZjwvZmlsZW5hbWU+CgkgICA8ZmlsZVR5cGU+UlBGX0ZJTEU8L2ZpbGVUeXBlPgoJICA8L0l0ZW0+CgkgIDxJdGVtPgoJICAgPGZpbGVuYW1lPnBsYXRmb3JtOi9kYXRhL2NkaW1hZ2VzL3NjYWxlZm9ybV9mcm9udGVuZC5ycGY8L2ZpbGVuYW1lPgoJICAgPGZpbGVUeXBlPlJQRl9GSUxFX1BSRV9JTlNUQUxMPC9maWxlVHlwZT4KCSAgPC9JdGVtPgoJIDwvZGF0YUZpbGVzPgoJPGNvbnRlbnRDaGFuZ2VTZXRzIGl0ZW1UeXBlPSJDRGF0YUZpbGVNZ3JfX0NvbnRlbnRDaGFuZ2VTZXQiIC8+Cgk8ZGF0YUZpbGVzIGl0ZW1UeXBlPSJDRGF0YUZpbGVNZ3JfX0RhdGFGaWxlIiAvPgoJPHBhdGNoRmlsZXMgLz4KPC9DRGF0YUZpbGVNZ3JfX0NvbnRlbnRzT2ZEYXRhRmlsZVhtbD4KPCEtLUdUQU9ubGluZUxpbnV4LS0+Cg=='
        HostLines = @(
            '0.0.0.0 test-s1.battleye.com',
            '0.0.0.0 paradise-s1.battleye.com'
        )
        HostNames = @(
            'test-s1.battleye.com',
            'paradise-s1.battleye.com'
        )
    }
    Enhanced = @{
        Folder = 'Grand Theft Auto V Enhanced'
        MetaSha256 = 'd02af4f8fba157ff0a800b8bac8c44ce928b5407f633634aaf278e4707044d8f'
        MetaBase64 = 'PD94bWwgdmVyc2lvbj0iMS4wIiBlbmNvZGluZz0iVVRGLTgiPz4KPCEtLUdUQU9ubGluZUxpbnV4LS0+CjxDRGF0YUZpbGVNZ3JfX0NvbnRlbnRzT2ZEYXRhRmlsZVhtbD4KIDxkaXNhYmxlZEZpbGVzIC8+CiA8aW5jbHVkZWRYbWxGaWxlcyBpdGVtVHlwZT0iQ0RhdGFGaWxlTWdyX19EYXRhRmlsZUFycmF5IiAvPgogPGluY2x1ZGVkRGF0YUZpbGVzIC8+CiA8ZGF0YUZpbGVzIGl0ZW1UeXBlPSJDRGF0YUZpbGVNZ3JfX0RhdGFGaWxlIj4KICA8SXRlbT4KICAgPGZpbGVuYW1lPnBsYXRmb3JtOi9kYXRhL2NkaW1hZ2VzL3NjYWxlZm9ybV9wbGF0Zm9ybV9wYy5ycGY8L2ZpbGVuYW1lPgogICA8ZmlsZVR5cGU+UlBGX0ZJTEU8L2ZpbGVUeXBlPgogICA8cmVnaXN0ZXJBcyAvPgogICA8bG9ja2VkIHZhbHVlPSJmYWxzZSIgLz4KICAgPGxvYWRDb21wbGV0ZWx5IHZhbHVlPSJmYWxzZSIgLz4KICAgPG92ZXJsYXkgdmFsdWU9ImZhbHNlIiAvPgogICA8cGF0Y2hGaWxlIHZhbHVlPSJmYWxzZSIgLz4KICAgPGRpc2FibGVkIHZhbHVlPSJmYWxzZSIgLz4KICAgPHBlcnNpc3RlbnQgdmFsdWU9ImZhbHNlIiAvPgogICA8ZW5mb3JjZUxzblNvcnRpbmcgdmFsdWU9InRydWUiIC8+CiAgIDxjb250ZW50cyAvPgogICA8aW5zdGFsbFBhcnRpdGlvbj5QQVJUSVRJT05fTk9ORTwvaW5zdGFsbFBhcnRpdGlvbj4KICA8L0l0ZW0+CiAgPEl0ZW0+CiAgIDxmaWxlbmFtZT5wbGF0Zm9ybTovZGF0YS9jZGltYWdlcy9zY2FsZWZvcm1fZnJvbnRlbmQucnBmPC9maWxlbmFtZT4KICAgPGZpbGVUeXBlPlJQRl9GSUxFX1BSRV9JTlNUQUxMPC9maWxlVHlwZT4KICAgPHJlZ2lzdGVyQXMgLz4KICAgPGxvY2tlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxsb2FkQ29tcGxldGVseSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxvdmVybGF5IHZhbHVlPSJmYWxzZSIgLz4KICAgPHBhdGNoRmlsZSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxkaXNhYmxlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxwZXJzaXN0ZW50IHZhbHVlPSJmYWxzZSIgLz4KICAgPGVuZm9yY2VMc25Tb3J0aW5nIHZhbHVlPSJ0cnVlIiAvPgogICA8Y29udGVudHMgLz4KICAgPGluc3RhbGxQYXJ0aXRpb24+UEFSVElUSU9OX05PTkU8L2luc3RhbGxQYXJ0aXRpb24+CiAgPC9JdGVtPgogIDxJdGVtPgogICA8ZmlsZW5hbWU+cGxhdGZvcm06L2RhdGEvY2RpbWFnZXMvc2NhbGVmb3JtX2Zyb250ZW5kX2dlbjkucnBmPC9maWxlbmFtZT4KICAgPGZpbGVUeXBlPlJQRl9GSUxFX1BSRV9JTlNUQUxMPC9maWxlVHlwZT4KICAgPHJlZ2lzdGVyQXMgLz4KICAgPGxvY2tlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxsb2FkQ29tcGxldGVseSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxvdmVybGF5IHZhbHVlPSJmYWxzZSIgLz4KICAgPHBhdGNoRmlsZSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxkaXNhYmxlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxwZXJzaXN0ZW50IHZhbHVlPSJmYWxzZSIgLz4KICAgPGVuZm9yY2VMc25Tb3J0aW5nIHZhbHVlPSJ0cnVlIiAvPgogICA8Y29udGVudHMgLz4KICAgPGluc3RhbGxQYXJ0aXRpb24+UEFSVElUSU9OX05PTkU8L2luc3RhbGxQYXJ0aXRpb24+CiAgPC9JdGVtPgogIDxJdGVtPgogICA8ZmlsZW5hbWU+cGxhdGZvcm06L2xldmVscy9ndGE1L3NjcmlwdC9zY3JpcHQucnBmPC9maWxlbmFtZT4KICAgPGZpbGVUeXBlPlJQRl9GSUxFX1BSRV9JTlNUQUxMPC9maWxlVHlwZT4KICAgPHJlZ2lzdGVyQXMgLz4KICAgPGxvY2tlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxsb2FkQ29tcGxldGVseSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxvdmVybGF5IHZhbHVlPSJmYWxzZSIgLz4KICAgPHBhdGNoRmlsZSB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxkaXNhYmxlZCB2YWx1ZT0iZmFsc2UiIC8+CiAgIDxwZXJzaXN0ZW50IHZhbHVlPSJmYWxzZSIgLz4KICAgPGVuZm9yY2VMc25Tb3J0aW5nIHZhbHVlPSJ0cnVlIiAvPgogICA8Y29udGVudHMgLz4KICAgPGluc3RhbGxQYXJ0aXRpb24+UEFSVElUSU9OX05PTkU8L2luc3RhbGxQYXJ0aXRpb24+CiAgPC9JdGVtPgogPC9kYXRhRmlsZXM+CiA8Y29udGVudENoYW5nZVNldHMgaXRlbVR5cGU9IkNEYXRhRmlsZU1ncl9fQ29udGVudENoYW5nZVNldCIgLz4KIDxwYXRjaEZpbGVzIC8+CiA8YWxsb3dlZEZvbGRlcnMgLz4KPC9DRGF0YUZpbGVNZ3JfX0NvbnRlbnRzT2ZEYXRhRmlsZVhtbD4KPCEtLUdUQU9ubGluZUxpbnV4LS0+Cg=='
        HostLines = @(
            '0.0.0.0 test-s1.battleye.com',
            '0.0.0.0 paradiseenhanced-s1.battleye.com'
        )
        HostNames = @(
            'test-s1.battleye.com',
            'paradiseenhanced-s1.battleye.com'
        )
    }
}
$EditionNames = @('Legacy', 'Enhanced')

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal -ArgumentList $identity
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-Elevated {
    if ($PSVersionTable.PSEdition -eq 'Core') {
        $exe = Join-Path $PSHOME 'pwsh.exe'
    } else {
        $exe = Join-Path $PSHOME 'powershell.exe'
    }
    $targetPath = $LocalScriptPath
    $tempScript = $null
    if (-not $targetPath -or -not (Test-Path -LiteralPath $targetPath)) {
        if (-not $ScriptText) {
            throw 'Cannot self-elevate this script. Open PowerShell as Administrator and run the command again.'
        }
        $tempScript = Join-Path ([IO.Path]::GetTempPath()) ('GTAOnlineLinux-{0}.ps1' -f [Guid]::NewGuid().ToString('N'))
        [IO.File]::WriteAllText($tempScript, $ScriptText, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
        $targetPath = $tempScript
    }
    $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$targetPath`" -Elevated"
    if ($Edition -ne '') { $argLine += " -Edition `"$Edition`"" }
    if ($GamePath -ne '') { $argLine += " -GamePath `"$GamePath`"" }
    Write-Host 'Administrator rights are required to edit the hosts file. Requesting elevation...'
    try {
        if ($tempScript) {
            $proc = Start-Process -FilePath $exe -Verb RunAs -ArgumentList $argLine -PassThru
            $proc.WaitForExit()
            Remove-Item -LiteralPath $tempScript -Force -ErrorAction SilentlyContinue
        } else {
            Start-Process -FilePath $exe -Verb RunAs -ArgumentList $argLine
        }
    } catch {
        if ($tempScript) { Remove-Item -LiteralPath $tempScript -Force -ErrorAction SilentlyContinue }
        throw
    }
}

function Get-Sha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-SteamRoots {
    $roots = New-Object System.Collections.Generic.List[string]
    $regPaths = @(
        'HKCU:\Software\Valve\Steam',
        'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam',
        'HKLM:\SOFTWARE\Valve\Steam'
    )
    foreach ($reg in $regPaths) {
        if (-not (Test-Path $reg)) { continue }
        foreach ($name in @('SteamPath', 'InstallPath')) {
            try {
                $props = Get-ItemProperty -Path $reg -Name $name -ErrorAction Stop
                $value = $props.$name
                if ($value) {
                    $value = $value.Replace('/', '\')
                    if (-not $roots.Contains($value)) { $roots.Add($value) }
                }
            } catch { }
        }
    }
    $candidates = @()
    if (${env:ProgramFiles(x86)}) { $candidates += Join-Path ${env:ProgramFiles(x86)} 'Steam' }
    if ($env:ProgramFiles) { $candidates += Join-Path $env:ProgramFiles 'Steam' }
    foreach ($candidate in $candidates) {
        if ((Test-Path $candidate) -and (-not $roots.Contains($candidate))) {
            $roots.Add($candidate)
        }
    }
    return $roots
}

function Get-SteamLibraries {
    $libs = New-Object System.Collections.Generic.List[string]
    foreach ($root in Get-SteamRoots) {
        if (-not (Test-Path $root)) { continue }
        if (-not $libs.Contains($root)) { $libs.Add($root) }
        $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
        if (-not (Test-Path $vdf)) { continue }
        foreach ($line in (Get-Content -LiteralPath $vdf -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*"path"\s+"(.+)"\s*$') {
                $p = $Matches[1].Replace('\\', '\')
                if (-not $libs.Contains($p)) { $libs.Add($p) }
            }
        }
    }
    return $libs
}

function Resolve-EditionName {
    param([string]$Requested)
    if ($Requested -ne '') {
        foreach ($name in $EditionNames) {
            if ($name -ieq $Requested) { return $name }
        }
        throw "Unknown edition '$Requested'. Use Legacy or Enhanced."
    }
    $found = @()
    foreach ($lib in (Get-SteamLibraries)) {
        foreach ($name in $EditionNames) {
            $folder = $Editions[$name].Folder
            $candidate = Join-Path (Join-Path $lib 'steamapps\common') $folder
            if (Test-Path (Join-Path $candidate 'x64\data')) { $found += $name }
        }
    }
    $found = @($found | Select-Object -Unique)
    if ($found.Count -eq 1) { return $found[0] }
    if ($found.Count -eq 0) {
        throw "Could not find GTA V Legacy or Enhanced automatically. Re-run with -Edition Legacy or -Edition Enhanced and -GamePath '...'."
    }
    throw 'Both GTA V Legacy and Enhanced were found. Re-run with -Edition Legacy or -Edition Enhanced.'
}

function Resolve-GtaPath {
    param([string]$EditionName, [string]$Override)
    $folder = $Editions[$EditionName].Folder
    if ($Override -ne '') {
        $trim = $Override.TrimEnd('\')
        $candidates = @(
            $trim,
            (Join-Path $trim "steamapps\common\$folder"),
            (Join-Path (Join-Path $trim 'common') $folder)
        )
        foreach ($candidate in $candidates) {
            if (Test-Path (Join-Path $candidate 'x64\data')) {
                $resolved = (Resolve-Path -LiteralPath $candidate).Path
                if ((Split-Path -Leaf $resolved) -ne $folder) {
                    throw "Path '$resolved' is not '$folder'. Check -Edition."
                }
                return $resolved
            }
        }
        throw "Could not find x64\data inside '$Override' for $EditionName. Pass the '$folder' install folder (the one containing x64)."
    }
    foreach ($lib in (Get-SteamLibraries)) {
        $candidate = Join-Path (Join-Path $lib 'steamapps\common') $folder
        if (Test-Path (Join-Path $candidate 'x64\data')) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }
    throw "Could not find Grand Theft Auto V $EditionName automatically. Re-run with -Edition $EditionName -GamePath 'C:\path\to\steamapps\common\$folder'."
}

try {
    if (-not (Test-IsAdmin)) {
        Invoke-Elevated
        exit 0
    }

    $editionName = Resolve-EditionName -Requested $Edition
    $info = $Editions[$editionName]
    $game = Resolve-GtaPath -EditionName $editionName -Override $GamePath
    Write-Host "GTA V ${editionName}: $game"

    # 1. Write the exact same startup.meta used by the matching Linux script.
    $dataDir = Join-Path $game 'x64\data'
    $metaPath = Join-Path $dataDir 'startup.meta'
    $backupPath = Join-Path $dataDir 'startup.meta.gtaol-backup'
    $metaBytes = [Convert]::FromBase64String($info.MetaBase64)

    if (Test-Path -LiteralPath $metaPath) {
        $existingHash = Get-Sha256 -Path $metaPath
        if ($existingHash -ne $info.MetaSha256) {
            if (-not (Test-Path -LiteralPath $backupPath)) {
                Copy-Item -LiteralPath $metaPath -Destination $backupPath -Force
                Write-Host "Backed up existing startup.meta to $backupPath"
            } else {
                Write-Host 'Existing startup.meta backup kept.'
            }
        } else {
            Write-Host "startup.meta already matches the GTAOnlineLinux $editionName file."
        }
    }
    [IO.File]::WriteAllBytes($metaPath, $metaBytes)
    $newHash = Get-Sha256 -Path $metaPath
    if ($newHash -ne $info.MetaSha256) {
        throw "startup.meta hash mismatch after writing: $newHash"
    }
    Write-Host "Installed startup.meta (SHA256 $newHash)."

    # 2. Block this edition's BattlEye hostnames in the Windows hosts file.
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    if (-not (Test-Path -LiteralPath $hostsPath)) {
        throw "Hosts file not found at $hostsPath"
    }
    $raw = [IO.File]::ReadAllText($hostsPath)
    $newline = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = $raw -split "\r?\n"
    $blocked = @{}
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if ($trimmed -eq '' -or $trimmed.StartsWith('#')) { continue }
        $parts = $trimmed -split '\s+'
        if ($parts.Length -lt 2) { continue }
        foreach ($part in $parts[1..($parts.Length - 1)]) {
            $hostName = $part.ToLowerInvariant()
            if ($info.HostNames -contains $hostName) { $blocked[$hostName] = $true }
        }
    }
    $toAdd = @()
    for ($i = 0; $i -lt $info.HostNames.Count; $i++) {
        if (-not $blocked.ContainsKey($info.HostNames[$i])) {
            $toAdd += $info.HostLines[$i]
        }
    }
    if ($toAdd.Count -gt 0) {
        $newText = $raw
        if ($newText.Length -gt 0 -and -not $newText.EndsWith("`n")) {
            $newText += $newline
        }
        $newText += ($toAdd -join $newline) + $newline
        [IO.File]::WriteAllText($hostsPath, $newText, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
        Write-Host 'Added BattlEye blocks to the hosts file:'
        foreach ($line in $toAdd) { Write-Host "  $line" }
    } else {
        Write-Host 'BattlEye hostnames are already blocked in the hosts file.'
    }

    Write-Host ''
    Write-Host "Done. Restart GTA V $editionName, then host/join a Friends Only or Invite Only session."
    Write-Host 'Every player in the session must have an identical startup.meta file.'
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    if ($Elevated) { Read-Host 'Press Enter to close' | Out-Null }
    exit 1
}

if ($Elevated) { Read-Host 'Press Enter to close' | Out-Null }
