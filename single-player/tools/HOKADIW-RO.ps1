param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Start','Stop','Check','Rates','RestoreRates','Shortcut')]
    [string]$Action
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$DbDir = Join-Path $Root '1_Database'
$ServerDir = Join-Path $Root '2_Server'
$ClientDir = Join-Path $Root '3_Client'
$Laragon = Join-Path $DbDir 'laragon.exe'
$RunServer = Join-Path $ServerDir 'runserver.bat'
$Ragnarok = Join-Path $ClientDir 'Ragnarok.exe'
$BattleConf = Join-Path $ServerDir 'conf\import\battle_conf.txt'

function Fail([string]$Message) {
    Write-Host "[ERROR] $Message" -ForegroundColor Red
    exit 1
}

function Assert-CoreFiles {
    if (!(Test-Path $Laragon)) { Fail 'Missing 1_Database\laragon.exe. Copy this helper into the RO_PreRenewal root.' }
    if (!(Test-Path $RunServer)) { Fail 'Missing 2_Server\runserver.bat. Copy this helper into the RO_PreRenewal root.' }
    if (!(Test-Path $Ragnarok)) { Fail 'Missing 3_Client\Ragnarok.exe. Copy this helper into the RO_PreRenewal root.' }
}

function Test-Port([int]$Port) {
    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

function Show-Diagnostics {
    Write-Host 'HOKADIW Ragnarok Offline diagnostic'
    Write-Host "Root: $Root"
    Write-Host ''

    $files = @(
        @{ Name='Laragon'; Path=$Laragon },
        @{ Name='runserver.bat'; Path=$RunServer },
        @{ Name='Ragnarok.exe'; Path=$Ragnarok }
    )

    foreach ($item in $files) {
        if (Test-Path $item.Path) { Write-Host "[OK]   $($item.Name)" }
        else { Write-Host "[MISS] $($item.Name) -> $($item.Path)" }
    }

    Write-Host ''
    Write-Host 'Processes:'
    foreach ($name in @('laragon','login-server','char-server','map-server','Ragnarok')) {
        $proc = Get-Process -Name $name -ErrorAction SilentlyContinue
        if ($proc) { Write-Host "[RUN]  $name PID=$($proc.Id -join ',')" }
        else { Write-Host "[OFF]  $name" }
    }

    Write-Host ''
    Write-Host 'Local rAthena ports:'
    foreach ($port in @(6900,6121,5121)) {
        if (Test-Port $port) { Write-Host "[OPEN]   $port" }
        else { Write-Host "[CLOSED] $port" }
    }
}

function Start-RO {
    Assert-CoreFiles
    Write-Host '=========================================='
    Write-Host ' HOKADIW Ragnarok Offline - Single Player'
    Write-Host '=========================================='
    Write-Host ''

    if (-not (Get-Process -Name 'laragon' -ErrorAction SilentlyContinue)) {
        Write-Host '[1/3] Starting Laragon / Database...'
        Start-Process -FilePath $Laragon -WorkingDirectory $DbDir
        Start-Sleep -Seconds 3
    } else {
        Write-Host '[1/3] Laragon is already running.'
    }

    $login = Get-Process -Name 'login-server' -ErrorAction SilentlyContinue
    $char = Get-Process -Name 'char-server' -ErrorAction SilentlyContinue
    $map = Get-Process -Name 'map-server' -ErrorAction SilentlyContinue

    if (-not ($login -and $char -and $map)) {
        Write-Host '[2/3] Starting rAthena...'
        Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', ('"' + $RunServer + '"') -WorkingDirectory $ServerDir
    } else {
        Write-Host '[2/3] rAthena is already running.'
    }

    $deadline = (Get-Date).AddSeconds(45)
    do {
        $ready = (Test-Port 6900) -and (Test-Port 6121) -and (Test-Port 5121)
        if ($ready) { break }
        Start-Sleep -Milliseconds 700
    } while ((Get-Date) -lt $deadline)

    if (-not $ready) {
        Write-Host '[WARN] Ports 6900/6121/5121 are not all listening.' -ForegroundColor Yellow
        Write-Host 'Check the login/char/map server windows, then run CHECK_RO.bat.'
        exit 1
    }

    Write-Host '[3/3] Starting Ragnarok client...'
    Start-Process -FilePath $Ragnarok -WorkingDirectory $ClientDir
    Write-Host 'Ready.'
}

function Stop-RO {
    foreach ($name in @('Ragnarok','Ragnarok_XKore','login-server','char-server','map-server')) {
        Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Stop-Process -Id $_.Id -Force -ErrorAction Stop
                Write-Host "Stopped $name (PID $($_.Id))"
            } catch {
                Write-Host "Could not stop $name (PID $($_.Id)): $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    }
    Write-Host ''
    Write-Host 'Laragon was intentionally left running.'
    Write-Host "Use Laragon's Stop All button if you also want to stop MariaDB/Apache/Nginx."
}

function Read-Multiplier([string]$Label, [double]$Default) {
    $raw = Read-Host "$Label multiplier (default $Default)"
    if ([string]::IsNullOrWhiteSpace($raw)) { return $Default }
    $value = 0.0
    if (-not [double]::TryParse($raw, [ref]$value) -or $value -le 0) {
        throw "Invalid multiplier: $raw"
    }
    return $value
}

function Set-Rates {
    if (!(Test-Path $BattleConf)) { Fail 'Missing 2_Server\conf\import\battle_conf.txt.' }

    Write-Host 'Single-player rate setup'
    Write-Host 'Example: 10 means 10x. A backup is created before editing.'
    Write-Host ''

    $base = Read-Multiplier 'Base EXP' 10
    $job = Read-Multiplier 'Job EXP' 10
    $drop = Read-Multiplier 'Normal drop' 3
    $card = Read-Multiplier 'Card drop' 5

    $basePct = [int][Math]::Round($base * 100)
    $jobPct = [int][Math]::Round($job * 100)
    $dropPct = [int][Math]::Round($drop * 100)
    $cardPct = [int][Math]::Round($card * 100)

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = "$BattleConf.hokadiw-backup-$stamp"
    Copy-Item $BattleConf $backup -Force

    $text = Get-Content $BattleConf -Raw
    $pattern = '(?s)\r?\n?// ===== HOKADIW SINGLE PLAYER BEGIN =====.*?// ===== HOKADIW SINGLE PLAYER END =====\r?\n?'
    $text = [regex]::Replace($text, $pattern, "`r`n")

    $block = @"
// ===== HOKADIW SINGLE PLAYER BEGIN =====
// Generated by HOKADIW-RO.ps1
base_exp_rate: $basePct
job_exp_rate: $jobPct
multi_level_up: yes

item_rate_common: $dropPct
item_rate_common_boss: $dropPct
item_rate_common_mvp: $dropPct
item_rate_heal: $dropPct
item_rate_heal_boss: $dropPct
item_rate_heal_mvp: $dropPct
item_rate_use: $dropPct
item_rate_use_boss: $dropPct
item_rate_use_mvp: $dropPct
item_rate_equip: $dropPct
item_rate_equip_boss: $dropPct
item_rate_equip_mvp: $dropPct
item_rate_card: $cardPct
item_rate_card_boss: $cardPct
item_rate_card_mvp: $cardPct
item_rate_mvp: $dropPct
item_rate_adddrop: $dropPct
item_group_rate: $dropPct
item_rate_treasure: $dropPct
// ===== HOKADIW SINGLE PLAYER END =====
"@

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($BattleConf, ($text.TrimEnd() + "`r`n" + $block + "`r`n"), $utf8NoBom)

    Write-Host "Updated: $BattleConf"
    Write-Host "Backup:  $backup"
    Write-Host "Base EXP ${base}x | Job EXP ${job}x | Drop ${drop}x | Card ${card}x"
    Write-Host 'Restart rAthena for changes to apply.'
}

function Restore-Rates {
    if (!(Test-Path $BattleConf)) { Fail 'Missing 2_Server\conf\import\battle_conf.txt.' }
    $text = Get-Content $BattleConf -Raw
    $pattern = '(?s)\r?\n?// ===== HOKADIW SINGLE PLAYER BEGIN =====.*?// ===== HOKADIW SINGLE PLAYER END =====\r?\n?'
    $newText = [regex]::Replace($text, $pattern, "`r`n")
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($BattleConf, ($newText.TrimEnd() + "`r`n"), $utf8NoBom)
    Write-Host 'Removed only the HOKADIW single-player rate block.'
    Write-Host 'Restart rAthena for changes to apply.'
}

function Create-Shortcut {
    Assert-CoreFiles
    $target = Join-Path $Root 'START_RO.bat'
    if (!(Test-Path $target)) { Fail 'Missing START_RO.bat in RO_PreRenewal root.' }
    $desktop = [Environment]::GetFolderPath('Desktop')
    $link = Join-Path $desktop 'Ragnarok Offline.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($link)
    $shortcut.TargetPath = $target
    $shortcut.WorkingDirectory = $Root
    $shortcut.Description = 'Start Ragnarok Offline Single Player'
    $shortcut.Save()
    Write-Host "Created: $link"
}

switch ($Action) {
    'Start' { Start-RO }
    'Stop' { Stop-RO }
    'Check' { Show-Diagnostics }
    'Rates' { Set-Rates }
    'RestoreRates' { Restore-Rates }
    'Shortcut' { Create-Shortcut }
}
