@echo off
setlocal EnableDelayedExpansion
title KONDOSCAN 0.1

:: --- keep the window alive if double-clicked ---
set "DOUBLECLICK=0"
echo %cmdcmdline% | find /i "%~nx0" >nul
if not errorlevel 1 set "DOUBLECLICK=1"

if "%DOUBLECLICK%"=="1" if not defined CPS_PINNED (
    set "CPS_PINNED=1"
    start "KONDOSCAN 0.1" cmd /k ""%~f0" %*"
    exit /b
)

findstr /c:"::PSSTART" "%~f0" >nul 2>&1
if errorlevel 1 (
    echo ERROR: engine marker missing - file truncated or edited.
    pause
    exit /b 1
)

where powershell >nul 2>&1
if errorlevel 1 (
    echo ERROR: powershell.exe not found on PATH.
    pause
    exit /b 1
)

set "CPS_COMMON=0"
set "CPS_BANNER=0"
set "CPS_QUIET=0"
set "CPS_CHECK=0"
set "CPS_INTERACTIVE=0"

if "%~1"=="" goto :prompt

:: ---------- argument mode ----------
set "CPS_TARGET=%~1"
set "CPS_PORTS=%~2"
if "%CPS_PORTS%"=="" set "CPS_PORTS=1-1024"
set "CPS_TIMEOUT=%~3"
if "%CPS_TIMEOUT%"=="" set "CPS_TIMEOUT=400"
set "CPS_THREADS=%~4"
if "%CPS_THREADS%"=="" set "CPS_THREADS=200"
for %%A in (%*) do (
    if /i "%%A"=="--common" set "CPS_COMMON=1"
    if /i "%%A"=="--banner" set "CPS_BANNER=1"
    if /i "%%A"=="--quiet"  set "CPS_QUIET=1"
    if /i "%%A"=="--check"  set "CPS_CHECK=1"
)
goto :run

:: ---------- interactive prompt ----------
:prompt
cls
echo.
echo   ============================================
echo     K O N D O S C A N   0 . 1
echo     TCP connect port scanner
echo   ============================================
echo.

:asktarget
set "CPS_TARGET="
set /p "CPS_TARGET=  Target host or IP: "
if "%CPS_TARGET%"=="" (
    echo   ^(required^)
    goto :asktarget
)
set "CPS_TARGET=%CPS_TARGET: =%"

echo.
echo   Port selection:
echo     [1] Common ports        ~40, fast
echo     [2] 1-1024              standard range
echo     [3] 1-65535             full sweep, slow
echo     [4] Custom list
echo     [5] Environment check only
echo.
set "SEL="
set /p "SEL=  Choice [1]: "
if "%SEL%"=="" set "SEL=1"

if "%SEL%"=="1" (
    set "CPS_COMMON=1"
    set "CPS_PORTS=common"
    goto :asktime
)
if "%SEL%"=="2" (
    set "CPS_PORTS=1-1024"
    goto :asktime
)
if "%SEL%"=="3" (
    set "CPS_PORTS=1-65535"
    goto :asktime
)
if "%SEL%"=="4" goto :askcustom
if "%SEL%"=="5" (
    set "CPS_CHECK=1"
    set "CPS_PORTS=1-1024"
    goto :asktime
)
echo   pick 1-5
goto :prompt

:askcustom
set "CPS_PORTS="
set /p "CPS_PORTS=  Ports (e.g. 22,80,443,8000-8100): "
if "%CPS_PORTS%"=="" goto :askcustom

:asktime
echo.
:asktimeout
set "CPS_TIMEOUT="
set /p "CPS_TIMEOUT=  Timeout per port, ms [400]: "
if "%CPS_TIMEOUT%"=="" set "CPS_TIMEOUT=400"
echo %CPS_TIMEOUT%| findstr /r "^[0-9][0-9]*$" >nul
if errorlevel 1 (
    echo   numbers only.
    goto :asktimeout
)

:askthreads
set "CPS_THREADS="
set /p "CPS_THREADS=  Threads [200]: "
if "%CPS_THREADS%"=="" set "CPS_THREADS=200"
echo %CPS_THREADS%| findstr /r "^[0-9][0-9]*$" >nul
if errorlevel 1 (
    echo   numbers only.
    goto :askthreads
)

set "BAN="
set /p "BAN=  Grab banners on open ports? [y/N]: "
if /i "%BAN%"=="y" (set "CPS_BANNER=1") else (set "CPS_BANNER=0")

set "CPS_INTERACTIVE=1"
echo.
set "GO="
set /p "GO=  Start scan of %CPS_TARGET%? [Y/n]: "
if /i "%GO%"=="n" goto :prompt
cls

:: ---------- run ----------
:run
echo.
echo   KONDOSCAN 0.1
echo   -------------
echo   Target  : %CPS_TARGET%
echo   Ports   : %CPS_PORTS% %CPS_COMMON%
echo   Timeout : %CPS_TIMEOUT%ms    Threads: %CPS_THREADS%
echo.

powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "try { $s = Get-Content -LiteralPath '%~f0' -Raw; $i = $s.IndexOf('::PSSTART'); if ($i -lt 0) { throw 'marker not found' }; Invoke-Expression $s.Substring($i + 9) } catch { Write-Host ('[!] ' + $_.Exception.Message) -ForegroundColor Red; Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray; exit 7 }"
set "RC=%errorlevel%"

echo.
if not "%RC%"=="0" (
    echo   [!] Exit code %RC%   2=DNS  7=engine error  8=no ports  9=bad args
) else (
    echo   Scan complete.
)

if "%CPS_INTERACTIVE%"=="1" (
    echo.
    set "AGAIN="
    set /p "AGAIN=  Scan another? [y/N]: "
    if /i "!AGAIN!"=="y" (
        set "CPS_COMMON=0"
        set "CPS_BANNER=0"
        set "CPS_CHECK=0"
        set "CPS_QUIET=0"
        goto :prompt
    )
    echo.
    pause
) else (
    if "%DOUBLECLICK%"=="1" pause
)
endlocal
exit /b

::PSSTART
$ErrorActionPreference = 'Stop'

$Target  = $env:CPS_TARGET
$Ports   = $env:CPS_PORTS
$Timeout = [int]$env:CPS_TIMEOUT
$Threads = [int]$env:CPS_THREADS
$Common  = ($env:CPS_COMMON -eq '1')
$Banner  = ($env:CPS_BANNER -eq '1')
$Quiet   = ($env:CPS_QUIET -eq '1')
$Check   = ($env:CPS_CHECK -eq '1')

if ($Threads -lt 1) { $Threads = 1 }
if ($Threads -gt 2000) { $Threads = 2000 }
if ($Timeout -lt 50) { $Timeout = 50 }

$LogPath = Join-Path $env:TEMP ("kondoscan_{0}.log" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
function Say($m, $c = 'Gray') {
    if (-not $Quiet) { Write-Host $m -ForegroundColor $c }
    Add-Content -LiteralPath $LogPath -Value ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $m)
}
function Hit($m) {
    Write-Host $m -ForegroundColor Green
    Add-Content -LiteralPath $LogPath -Value ("{0}  {1}" -f (Get-Date -Format 'HH:mm:ss'), $m)
}

Say "[i] log: $LogPath" DarkGray

if ($Check) {
    Say "[check] powershell   : $($PSVersionTable.PSVersion)" Cyan
    Say "[check] langmode     : $($ExecutionContext.SessionState.LanguageMode)" Cyan
    $ep = try { Get-ExecutionPolicy } catch { 'unknown' }
    Say "[check] exec policy  : $ep" Cyan
    $tempOk = $false
    try { $t = Join-Path $env:TEMP ("k_{0}.tmp" -f $RANDOM); 'x' | Set-Content $t; $tempOk = Test-Path $t; Remove-Item $t -Force } catch {}
    Say "[check] temp writable: $tempOk" Cyan
    $ip = $null
    try { $ip = ([Net.Dns]::GetHostAddresses($Target) | Where-Object AddressFamily -eq 'InterNetwork' | Select-Object -First 1).IPAddressToString } catch {}
    if ($ip) {
        Say "[check] resolved     : $Target -> $ip" Green
        $c = New-Object Net.Sockets.TcpClient
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $ok = $false
        try { $tk = $c.ConnectAsync($ip, 443); if ($tk.Wait(3000)) { $ok = $tk.Status -eq 'RanToCompletion' } } catch {}
        Say ("[check] connect 443  : {0} ({1} ms)" -f $ok, $sw.ElapsedMilliseconds) $(if ($ok) { 'Green' } else { 'Yellow' })
        try { $c.Close() } catch {}
    } else { Say "[check] resolved     : FAILED" Red }
    Say "[check] engine runs." Cyan
    exit 0
}

$CommonPorts = @(21,22,23,25,53,80,110,111,135,139,143,443,445,587,993,995,1433,1521,
                 1723,2049,2375,3306,3389,5432,5900,5985,6379,8000,8008,8080,8081,
                 8443,8888,9000,9090,9200,10000,27017,5000,5060)
$Services = @{
    21='ftp'; 22='ssh'; 23='telnet'; 25='smtp'; 53='dns'; 80='http'; 110='pop3'
    111='rpcbind'; 135='msrpc'; 139='netbios'; 143='imap'; 443='https'; 445='smb'
    587='submission'; 993='imaps'; 995='pop3s'; 1433='mssql'; 1521='oracle'
    3306='mysql'; 3389='rdp'; 5432='postgres'; 5900='vnc'; 6379='redis'
    8000='http-alt'; 8080='http-proxy'; 8443='https-alt'; 9200='elasticsearch'; 27017='mongodb'
}

if ($Common) { $Ports = ($CommonPorts -join ',') }

$set = New-Object 'System.Collections.Generic.HashSet[int]'
foreach ($part in $Ports.Split(',')) {
    $p = $part.Trim()
    if ($p -match '^(\d+)\s*-\s*(\d+)$') {
        $a = [int]$Matches[1]; $b = [int]$Matches[2]
        if ($a -gt $b) { $t = $a; $a = $b; $b = $t }
        if ($a -lt 1) { $a = 1 }; if ($b -gt 65535) { $b = 65535 }
        for ($x = $a; $x -le $b; $x++) { [void]$set.Add($x) }
    } elseif ($p -match '^\d+$') {
        $v = [int]$p
        if ($v -ge 1 -and $v -le 65535) { [void]$set.Add($v) }
    } elseif ($p -ne '') { Say "[!] bad port token: $p" DarkYellow }
}
$portList = @($set | Sort-Object)
if ($portList.Count -eq 0) { Say "[!] no valid ports in '$Ports'" Red; exit 8 }
Say "[i] $($portList.Count) ports queued" DarkGray

try { $ip = ([Net.Dns]::GetHostAddresses($Target) | Where-Object AddressFamily -eq 'InterNetwork' | Select-Object -First 1).IPAddressToString }
catch { Say "[!] DNS failed for $Target" Red; exit 2 }
if (-not $ip) { Say "[!] no IPv4 for $Target" Red; exit 2 }
Say "[i] $Target -> $ip" DarkGray

$entries = New-Object System.Collections.Generic.List[object]
$sw = [Diagnostics.Stopwatch]::StartNew()
$open = 0; $closed = 0; $filtered = 0; $idx = 0
$total = $portList.Count

function Grab-Banner($client, $port) {
    if (-not $Banner) { return '' }
    try {
        $client.ReceiveTimeout = 700
        $s = $client.GetStream()
        if ($port -in 80,8080,8000,8008,8888,443,8443) {
            $probe = [Text.Encoding]::ASCII.GetBytes("HEAD / HTTP/1.0`r`nHost: $Target`r`n`r`n")
            $s.Write($probe, 0, $probe.Length); $s.Flush()
        }
        $buf = New-Object byte[] 256
        $n = $s.Read($buf, 0, $buf.Length)
        if ($n -gt 0) {
            $txt = [Text.Encoding]::ASCII.GetString($buf, 0, $n)
            return (($txt -split "`r?`n") | Where-Object { $_.Trim() } | Select-Object -First 1).Trim()
        }
    } catch {}
    return ''
}

try {
    while ($idx -lt $total -or $entries.Count -gt 0) {

        while ($entries.Count -lt $Threads -and $idx -lt $total) {
            $port = $portList[$idx]; $idx++
            $c = New-Object Net.Sockets.TcpClient
            $c.NoDelay = $true
            $task = $c.ConnectAsync($ip, $port)
            [void]$entries.Add([pscustomobject]@{
                Port = $port; Client = $c; Task = $task; Born = $sw.ElapsedMilliseconds
            })
        }

        if ($entries.Count -eq 0) { break }

        $arr = [System.Threading.Tasks.Task[]]@($entries | ForEach-Object { $_.Task })
        $done = [System.Threading.Tasks.Task]::WaitAny($arr, 150)

        if ($done -ge 0) {
            $e = $entries[$done]
            if ($e.Task.Status -eq 'RanToCompletion') {
                $open++
                $svc = $Services[$e.Port]
                if (-not $svc) { $svc = 'unknown' }
                $line = "[+] {0}/tcp open  {1}" -f $e.Port, $svc
                $b = Grab-Banner $e.Client $e.Port
                if ($b) { $line = "$line  :: $b" }
                Hit $line
                try { $e.Client.Close() } catch {}
            } else {
                $closed++
                try { $e.Client.Close() } catch {}
            }
            $entries.RemoveAt($done)
        }

        $now = $sw.ElapsedMilliseconds
        for ($k = $entries.Count - 1; $k -ge 0; $k--) {
            if (($now - $entries[$k].Born) -ge $Timeout) {
                $filtered++
                try { $entries[$k].Client.Close() } catch {}
                $entries.RemoveAt($k)
            }
        }

        if (-not $Quiet -and (($closed + $open + $filtered) % 500) -lt 2) {
            $pct = [math]::Round(100 * ($closed + $open + $filtered) / $total, 1)
            Write-Host ("    {0}/{1} ({2}%) open={3}" -f ($closed + $open + $filtered), $total, $pct, $open) -ForegroundColor DarkGray
        }
    }
}
finally {
    foreach ($e in $entries) { try { $e.Client.Close() } catch {} }
}

$sw.Stop()
Say ""
Say ("[i] scanned={0} open={1} closed={2} filtered={3} in {4}s" -f $total, $open, $closed, $filtered, [math]::Round($sw.Elapsed.TotalSeconds, 1)) Cyan
Say "[i] log: $LogPath" DarkGray
if ($open -eq 0) { Say "[i] no open ports" Yellow }
exit 0