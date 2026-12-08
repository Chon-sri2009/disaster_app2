# Starts the backend behind a Cloudflare Quick Tunnel (testing only). See RUNBOOK.md.
# Stopping this script is the kill switch: it stops the server and the tunnel.
param(
    [int]$Port = 8081,
    [switch]$RunApp,    # also run the Windows app against the tunnel address
    [switch]$NoTunnel,  # server and health check only, nothing becomes public
    [string]$Config     # station file; default is stations.json next to this script
)
$ErrorActionPreference = 'Stop'
$server = $null
$tunnel = $null
$url = $null
$code = 0
$serverLog = Join-Path $env:TEMP "disaster_server_$Port.log"
$serverOut = Join-Path $env:TEMP "disaster_server_$Port.out.log"
$tunnelLog = Join-Path $env:TEMP "disaster_tunnel_$Port.log"
$tunnelOut = Join-Path $env:TEMP "disaster_tunnel_$Port.out.log"
# resolved now: a relative -Config means relative to where the command was typed
if ($Config) { $Config = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Config) }
else { $Config = Join-Path $PSScriptRoot 'stations.json' }

function Find-Program($name) {
    $found = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $found) { throw "$name was not found on PATH." }
    $found.Source
}

function Stop-Tree($process) {
    if ($process -and -not $process.HasExited) {
        $ErrorActionPreference = 'Continue'
        & taskkill.exe /PID $process.Id /T /F 2>&1 | Out-Null
        $null = $process.WaitForExit(5000)
    }
}

# $null when every station key is safe to expose, else why not. A failed check is a reason too.
function Get-KeyProblem($python, $config) {
    $check = "import json,sys; load=lambda p: json.load(open(p,encoding='utf-8')).values(); ex={v.get('key') for v in load('stations.example.json')}; print(sum(not isinstance(k,str) or len(k)<24 or k in ex for k in (v.get('key') for v in load(sys.argv[1]))))"
    try {
        $weak = & $python -c $check $config
        if ($LASTEXITCODE -eq 0 -and "$weak" -match '^\d+$') {
            if ("$weak" -eq '0') { return $null }
            return "$weak station key(s) in $config are the example key or shorter than 24 characters, so fake readings could be sent"
        }
    } catch {}
    "the station keys in $config could not be checked"
}

function Get-LogTail($path) {
    if (Test-Path $path) { (Get-Content $path -Tail 15) -join "`n" }
}

Push-Location $PSScriptRoot   # sensors.db and .env live here
try {
    if ($RunApp -and $NoTunnel) { throw 'The app only accepts https addresses: -RunApp needs the tunnel.' }
    $python = Find-Program 'python'
    if (-not $NoTunnel) { $cloudflared = Find-Program 'cloudflared' }
    if ($RunApp) { $null = Find-Program 'flutter' }
    if (-not (Test-Path -LiteralPath $Config -PathType Leaf)) { throw "Station file not found: $Config (copy stations.example.json)." }

    # Windows lets a second server bind a port that is already in use, so look first.
    if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
        throw "Something already listens on port $Port. Stop it, or pass -Port <number>."
    }

    $problem = Get-KeyProblem $python $Config
    if ($problem) {
        if (-not $NoTunnel) { throw "Refusing to open a tunnel: $problem. Change the keys (and the devices') first, or use -NoTunnel." }
        Write-Warning "$problem. A tunnel start will be refused."
    }

    $feeds = (& $python -c "import tmd_poller; print(' '.join(tmd_poller.FEED_URLS))").Split(' ')
    $serverArgs = @('-u', 'sensor_ingest.py', '--host', '127.0.0.1', '--port', "$Port", '--config', "`"$Config`"")   # never --admin
    foreach ($feed in $feeds) { $serverArgs += @('--tmd-feed', $feed) }
    $server = Start-Process $python -ArgumentList $serverArgs -PassThru -NoNewWindow `
        -RedirectStandardOutput $serverOut -RedirectStandardError $serverLog

    $deadline = (Get-Date).AddSeconds(30)
    while ($true) {
        if ($server.HasExited) { throw "The server stopped while starting:`n$(Get-LogTail $serverLog)" }
        try {
            $null = Invoke-WebRequest "http://127.0.0.1:$Port/health" -UseBasicParsing -TimeoutSec 2
            break
        } catch {}
        if ((Get-Date) -gt $deadline) { throw "No answer from /health after 30 s. Log: $serverLog" }
        Start-Sleep -Milliseconds 500
    }
    Write-Host "Server is up on http://127.0.0.1:$Port (log: $serverLog)"

    if (-not $NoTunnel) {
        $tunnel = Start-Process $cloudflared -PassThru -NoNewWindow `
            -ArgumentList @('tunnel', '--no-autoupdate', '--url', "http://127.0.0.1:$Port") `
            -RedirectStandardOutput $tunnelOut -RedirectStandardError $tunnelLog
        $deadline = (Get-Date).AddSeconds(60)
        while (-not $url) {
            # a quick tunnel name has hyphens; api.trycloudflare.com (in error lines) does not
            $hit = Select-String -Path $tunnelLog -Pattern 'https://[a-z0-9]+(-[a-z0-9]+)+\.trycloudflare\.com' -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($hit) { $url = $hit.Matches[0].Value; break }
            if ($tunnel.HasExited) { throw "cloudflared stopped without giving an address:`n$(Get-LogTail $tunnelLog)" }
            if ((Get-Date) -gt $deadline) { throw "No tunnel address after 60 s:`n$(Get-LogTail $tunnelLog)" }
            Start-Sleep -Milliseconds 500
        }
        $defines = @("--dart-define=SENSOR_SNAPSHOT_URL=$url/snapshot", "--dart-define=ALERT_SNAPSHOT_URL=$url/alerts")
        Write-Host ''
        Write-Host "Public address: $url" -ForegroundColor Green
        Write-Host 'It can take a few seconds to start answering, and it changes on every start.'
        Write-Host 'From the project folder:'
        Write-Host "  flutter run -d windows $($defines -join ' ')"
        Write-Host "  flutter build apk $($defines -join ' ')"
        Write-Host ''
    }

    if ($RunApp) {
        Write-Host 'Running the app. Quit it to stop the server and the tunnel.'
        Push-Location (Split-Path $PSScriptRoot -Parent)
        try {
            & flutter run -d windows $defines
            if ($LASTEXITCODE -ne 0) { throw "flutter run failed (exit $LASTEXITCODE)." }
        } finally { Pop-Location }
    } else {
        Write-Host 'Press Enter or Ctrl+C to stop.'
        if ([Console]::IsInputRedirected) {
            $null = [Console]::In.ReadLine()
        } else {
            while ($true) {
                if ($server.HasExited) { throw "The server stopped by itself. Log: $serverLog" }
                if ($tunnel -and $tunnel.HasExited) { throw 'The tunnel stopped by itself.' }
                if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Enter') { break }
                Start-Sleep -Milliseconds 300
            }
        }
    }
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    $code = 1
} finally {
    Stop-Tree $tunnel   # tunnel first, so nothing public reaches a half-stopped server
    Stop-Tree $server
    # cloudflared's error lines can quote request addresses, which carry positions
    if ($url) { Remove-Item $tunnelLog, $tunnelOut -Force -ErrorAction SilentlyContinue }
    Pop-Location
    if ($server) { Write-Host 'Stopped.' }
}
exit $code
