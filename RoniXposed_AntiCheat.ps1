# RoniXposed Anti-Cheat v2.0
# Read-only scan. Nothing is uploaded. Run in 64-bit PowerShell as Administrator.

$Discord   = 'https://discord.gg/V8REkgbsPr'
$Emulators = 'HD-Player', 'dnplayer', 'LdVBoxHeadless', 'MEmuHeadless', 'AndroidProcess'
$BadNames  = 'cheatengine|processhacker|systeminformer|extremeinjector|xenos|aimbot|x64dbg|ollydbg|reclass'
$Findings  = [ordered]@{}
$Version   = '2.0'
$LogDir    = Join-Path ([Environment]::GetFolderPath('Desktop')) 'RoniXposed_Logs'
$Stamp     = Get-Date -Format yyyyMMdd_HHmmss
$LogFile   = Join-Path $LogDir "RoniXposed_$Stamp.log"
New-Item -ItemType Directory -Path $LogDir -Force | Out-Null

# Every line is written at once, so the log survives even if the window is closed
function Write-Log($Text) { Add-Content -LiteralPath $LogFile -Value "$(Get-Date -Format 'HH:mm:ss')  $Text" -Encoding UTF8 }

function Show-Banner {
    Clear-Host
    Write-Host @'

 _____             ___   __                         _
|  __ \           (_) \ / /                        | |
| |__) |___  _ __  _ \ V / _ __   ___  ___  ___  __| |
|  _  // _ \| '_ \| | > < | '_ \ / _ \/ __|/ _ \/ _` |
| | \ \ (_) | | | | |/ . \| |_) | (_) \__ \  __/ (_| |
|_|  \_\___/|_| |_|_/_/ \_\ .__/ \___/|___/\___|\__,_|
                          | |
                          |_|
'@ -ForegroundColor Magenta
    Write-Host "  ANTI-CHEAT v$Version  |  LOCAL SCAN  |  OPEN SOURCE" -ForegroundColor Cyan
    Write-Host "  $Discord`n" -ForegroundColor DarkGray
}

function Show-Credits {
    Write-Host ''
    $lines = '+------------------------------------------+',
             '|      CRAFTED BY  R O N I X P O S E D     |',
             '|   Play fair. Stay clean. Expose cheats.  |',
             '|   Idea inspired by UN-PC-Check project   |',
             '+------------------------------------------+'
    foreach ($l in $lines) { Write-Host "    $l" -ForegroundColor Magenta; Start-Sleep -Milliseconds 150 }
    Write-Host "    Join us: $Discord`n" -ForegroundColor Cyan
}

function Add-Finding($Level, $Check, $Detail) {
    $key = "$Check|$Detail"
    if ($Findings.Contains($key)) { return }
    $Findings[$key] = [pscustomobject]@{ Time = Get-Date -Format 'HH:mm:ss'; Level = $Level; Check = $Check; Detail = $Detail }
    Write-Log "[$Level] $Check : $Detail"
    $color = switch ($Level) { 'HIGH' { 'Red' } 'REVIEW' { 'Yellow' } default { 'Gray' } }
    Write-Host "  [$Level] $Check : $Detail" -ForegroundColor $color
}

function Test-Signed($Path) {
    (Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction SilentlyContinue).Status -eq 'Valid'
}

function Test-Processes {
    foreach ($p in Get-Process) {
        if ($p.ProcessName -match $BadNames) { Add-Finding 'HIGH' 'Cheat tool process' "$($p.ProcessName) $($p.Path)" }
    }
}

function Test-EmulatorModules {
    $running = @(Get-Process -Name $Emulators -ErrorAction SilentlyContinue)
    if (-not $running) { Add-Finding 'REVIEW' 'Emulator' 'No emulator running, DLL check skipped'; return }
    foreach ($p in $running) {
        try {
            foreach ($m in $p.Modules) {
                if (-not (Test-Signed $m.FileName)) { Add-Finding 'REVIEW' 'Unsigned DLL in emulator' $m.FileName }
            }
        } catch { Add-Finding 'REVIEW' 'Emulator' "Could not read modules of $($p.ProcessName)" }
    }
}

function Test-Drivers {
    foreach ($d in Get-CimInstance Win32_SystemDriver -Filter "State='Running'") {
        if (-not $d.PathName) { continue }
        $path = $d.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot -replace '^system32', "$env:SystemRoot\System32"
        if ((Test-Path -LiteralPath $path) -and -not (Test-Signed $path)) { Add-Finding 'HIGH' 'Unsigned driver' $path }
    }
}

function Test-System {
    foreach ($x in (Get-MpPreference -ErrorAction SilentlyContinue).ExclusionPath) {
        Add-Finding 'REVIEW' 'Defender exclusion' $x
    }
    $since = (Get-Date).AddHours(-24)
    foreach ($f in @{ LogName = 'Security'; Id = 1102 }, @{ LogName = 'System'; Id = 104 }) {
        $f.StartTime = $since
        if (Get-WinEvent -FilterHashtable $f -MaxEvents 1 -ErrorAction SilentlyContinue) {
            Add-Finding 'HIGH' 'Event log cleared' "$($f.LogName) log, last 24h"
        }
    }
    if (Get-Process -Name adb, HD-Adb -ErrorAction SilentlyContinue) { Add-Finding 'REVIEW' 'ADB' 'ADB process is running' }
}

function Test-Security {
    try {
        $t = Get-Tpm -ErrorAction Stop
        $level = if ($t.TpmPresent -and $t.TpmReady) { 'INFO' } else { 'REVIEW' }
        Add-Finding $level 'TPM' "Present=$($t.TpmPresent) Ready=$($t.TpmReady)"
    } catch { Add-Finding 'REVIEW' 'TPM' 'Could not read' }
    try {
        $on = Confirm-SecureBootUEFI -ErrorAction Stop
        Add-Finding $(if ($on) { 'INFO' } else { 'REVIEW' }) 'Secure Boot' "Enabled=$on"
    } catch { Add-Finding 'REVIEW' 'Secure Boot' 'Not supported or could not read' }
    $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue
    if ($dg) {
        $hvci = $dg.SecurityServicesRunning -contains 2
        Add-Finding $(if ($hvci) { 'INFO' } else { 'REVIEW' }) 'Core Isolation (Memory Integrity)' "Running=$hvci"
        Add-Finding 'INFO' 'Virtualization Based Security' "Running=$($dg.VirtualizationBasedSecurityStatus -eq 2)"
    } else { Add-Finding 'REVIEW' 'Core Isolation' 'Could not read' }
    if ((bcdedit /enum '{current}' | Out-String) -match 'testsigning\s+Yes') { Add-Finding 'HIGH' 'Test Signing' 'ON (unsigned drivers can load)' }
    foreach ($d in Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object InstanceId -match 'VEN_10EE') {
        Add-Finding 'REVIEW' 'Possible DMA hardware' $d.FriendlyName
    }
}

function Export-Report($Player, $Match) {
    $enc  = { param($s) [System.Net.WebUtility]::HtmlEncode([string]$s) }
    $high = @($Findings.Values | Where-Object Level -eq 'HIGH').Count
    $review = @($Findings.Values | Where-Object Level -eq 'REVIEW').Count
    $verdict = if ($high) { 'FAIL - manual check needed' } elseif ($review) { 'REVIEW' } else { 'PASS' }
    Write-Log "VERDICT: $verdict (HIGH=$high REVIEW=$review)"
    $rows = foreach ($r in $Findings.Values) {
        "<tr><td>$($r.Time)</td><td>$($r.Level)</td><td>$(& $enc $r.Check)</td><td>$(& $enc $r.Detail)</td></tr>"
    }
    $html = @"
<meta charset="utf-8"><title>RoniXposed Report</title>
<body style="background:#0d0d12;color:#eee;font-family:Segoe UI;padding:24px">
<h1 style="color:#ff3b5c">RoniXposed Anti-Cheat</h1>
<p>Player: $(& $enc $Player) | Match: $(& $enc $Match) | $(Get-Date)</p>
<h2>$verdict</h2>
<table border="1" cellpadding="6" style="border-collapse:collapse">
<tr><th>Time</th><th>Level</th><th>Check</th><th>Detail</th></tr>$($rows -join '')</table>
<p><a style="color:#8ab4ff" href="$Discord">Discord</a></p>
"@
    $file = Join-Path $LogDir "RoniXposed_$Stamp.html"
    Set-Content -LiteralPath $file -Value $html -Encoding UTF8
    Write-Host "`n  Verdict: $verdict`n  Report: $file`n  Log: $LogFile" -ForegroundColor Cyan
}

function Start-RoniXposed {
    Show-Banner
    Write-Host '  Opening RoniXposed Discord, press Accept Invite to join...' -ForegroundColor Cyan
    Start-Process $Discord

    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $admin) { Write-Host '  Run as Administrator.' -ForegroundColor Red; Read-Host '  Press Enter'; return }

    Write-Host '  Scans processes, emulator DLLs, drivers, Defender exclusions, event logs, ADB,'
    Write-Host "  TPM, Secure Boot, Core Isolation. Saved only in: $LogDir"
    if ((Read-Host '  Continue? (y/n)') -ne 'y') { return }
    $player = Read-Host '  Player name'
    $match  = Read-Host '  Match code'
    $os     = (Get-CimInstance Win32_OperatingSystem)
    Write-Log "RoniXposed v$Version | Player=$player | Match=$match | PC=$env:COMPUTERNAME | $($os.Caption) $($os.BuildNumber)"

    try {
        $steps = [ordered]@{
            'Processes'        = { Test-Processes }
            'Emulator DLLs'    = { Test-EmulatorModules }
            'Drivers'          = { Test-Drivers }
            'System traces'    = { Test-System }
            'Security (TPM)'   = { Test-Security }
        }
        $i = 0
        foreach ($name in $steps.Keys) {
            $i++
            Write-Host "`n  [$i/$($steps.Count)] Scanning $name..." -ForegroundColor Cyan
            Write-Log "Scanning $name"
            & $steps[$name]
        }
        if ((Read-Host "`n  Start live watch during match? (y/n)") -eq 'y') {
            Write-Host '  Watching. Press Q to stop.' -ForegroundColor Green
            Write-Log 'Live watch started'
            while (-not ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q')) {
                Test-Processes; Test-EmulatorModules
                Start-Sleep -Seconds 10
            }
        }
    } finally {
        Export-Report $player $match
        Write-Log 'Scanner closed'
    }
    Show-Credits
    Read-Host '  Press Enter to exit'
}

Start-RoniXposed
