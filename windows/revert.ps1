<#
.SYNOPSIS
    GTAOnlineLinux Windows helper: reverts the changes made by apply.ps1.

.DESCRIPTION
    Restores the original startup.meta if one was backed up (otherwise removes
    the GTAOnlineLinux startup.meta if it still matches) and removes the
    BattlEye hostname blocks added by apply.ps1 from the Windows hosts file.

    Why apply.ps1 changed those parts: startup.meta puts you in the same
    session pool as a Linux player, and the hosts blocks stop BattlEye from
    separating/kicking Windows players from that session. Reverting restores
    normal public matching and BattlEye connectivity.

.PARAMETER Edition
    Which game edition to revert: Legacy or Enhanced. If omitted, it is
    auto-detected when only one edition is installed.

.PARAMETER GamePath
    Optional path to the game's install folder (the folder containing x64).
    Auto-detected from Steam when omitted.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\revert.ps1 -Edition Legacy

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\revert.ps1 -Edition Enhanced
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

$Editions = @{
    Legacy = @{
        Folder = 'Grand Theft Auto V'
        MetaSha256 = '2a09d26206abb3be25f428e79c318bc682c2bfcf5c729f3e1e479816eba4f140'
        HostLines = @(
            '0.0.0.0 test-s1.battleye.com',
            '0.0.0.0 paradise-s1.battleye.com'
        )
    }
    Enhanced = @{
        Folder = 'Grand Theft Auto V Enhanced'
        MetaSha256 = 'd02af4f8fba157ff0a800b8bac8c44ce928b5407f633634aaf278e4707044d8f'
        HostLines = @(
            '0.0.0.0 test-s1.battleye.com',
            '0.0.0.0 paradiseenhanced-s1.battleye.com'
        )
    }
}
$EditionNames = @('Legacy', 'Enhanced')
$SharedTestLine = '0.0.0.0 test-s1.battleye.com'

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

    # 1. Restore the original startup.meta if one was backed up, otherwise remove ours.
    $dataDir = Join-Path $game 'x64\data'
    $metaPath = Join-Path $dataDir 'startup.meta'
    $backupPath = Join-Path $dataDir 'startup.meta.gtaol-backup'

    if (Test-Path -LiteralPath $backupPath) {
        Copy-Item -LiteralPath $backupPath -Destination $metaPath -Force
        Remove-Item -LiteralPath $backupPath -Force
        Write-Host 'Restored the original startup.meta from backup.'
    } elseif (Test-Path -LiteralPath $metaPath) {
        $hash = Get-Sha256 -Path $metaPath
        if ($hash -eq $info.MetaSha256) {
            Remove-Item -LiteralPath $metaPath -Force
            Write-Host 'Removed startup.meta.'
        } else {
            Write-Host "startup.meta was modified after apply.ps1 installed it (hash $hash); leaving it in place." -ForegroundColor Yellow
        }
    } else {
        Write-Host 'No startup.meta found; nothing to restore.'
    }

    # 2. Remove this edition's BattlEye host entries from the hosts file.
    $hostsPath = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
    if (-not (Test-Path -LiteralPath $hostsPath)) {
        throw "Hosts file not found at $hostsPath"
    }
    $raw = [IO.File]::ReadAllText($hostsPath)
    $newline = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = $raw -split "\r?\n"

    $otherName = if ($editionName -eq 'Legacy') { 'Enhanced' } else { 'Legacy' }
    $otherHostLines = $Editions[$otherName].HostLines
    $otherBlocked = $false
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        foreach ($otherLine in $otherHostLines) {
            if ($otherLine -eq $SharedTestLine) { continue }
            if ($trimmed -eq $otherLine) { $otherBlocked = $true }
        }
    }
    $removeLines = New-Object System.Collections.Generic.List[string]
    foreach ($line in $info.HostLines) {
        if ($line -eq $SharedTestLine -and $otherBlocked) { continue }
        $removeLines.Add($line)
    }

    $kept = New-Object System.Collections.Generic.List[string]
    $removed = 0
    foreach ($line in $lines) {
        if ($removeLines.Contains($line.Trim())) {
            $removed++
            continue
        }
        $kept.Add($line)
    }
    if ($removed -gt 0) {
        $newText = $kept.ToArray() -join $newline
        [IO.File]::WriteAllText($hostsPath, $newText, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
        if ($removed -eq 1) {
            Write-Host 'Removed 1 BattlEye host entry from the hosts file.'
        } else {
            Write-Host "Removed $removed BattlEye host entries from the hosts file."
        }
    } else {
        Write-Host 'No BattlEye host entries found in the hosts file.'
    }

    Write-Host ''
    Write-Host 'Done. Restart the game to use the normal public sessions again.'
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    if ($Elevated) { Read-Host 'Press Enter to close' | Out-Null }
    exit 1
}

if ($Elevated) { Read-Host 'Press Enter to close' | Out-Null }
