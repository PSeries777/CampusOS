[CmdletBinding()]
param([string]$DbBrowserPath)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'
$npm = (Get-Command npm.cmd -CommandType Application).Source
$node = (Get-Command node.exe -CommandType Application).Source
$powerShell = (Get-Command powershell.exe -CommandType Application).Source
$frontUrl = 'http://127.0.0.1:5173/'
$backendUrl = 'http://127.0.0.1:8080'

function Assert-FreePorts {
    foreach ($port in 8080, 5173) {
        $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $port)
        $listener.ExclusiveAddressUse = $true
        try {
            $listener.Start()
        } catch {
            throw "Cannot bind 127.0.0.1:${port}. Check for an existing server or a reserved port. No process was stopped."
        } finally {
            $listener.Stop()
        }
    }
}

function Wait-ForHttp($url, $name, $process, [switch]$Health) {
    $timeout = [Diagnostics.Stopwatch]::StartNew()
    while ($timeout.Elapsed.TotalSeconds -lt 60) {
        if ($process.HasExited) { throw "$name exited. Check its PowerShell window for details." }
        try {
            $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 2
            if ($response.StatusCode -eq 200) {
                if (!$Health -or (ConvertFrom-Json $response.Content).success -eq $true) { return }
            }
        } catch {
            # The server may still be starting.
        }
        Start-Sleep -Milliseconds 500
    }
    throw "$name did not become ready at $url within 60 seconds. Check its PowerShell window and stop any demo servers with Ctrl+C before retrying."
}

function Start-DemoServer($directory, $command) {
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
    Start-Process -FilePath $powerShell -ArgumentList '-NoLogo', '-NoProfile', '-NoExit', '-EncodedCommand', $encoded -WorkingDirectory $directory -PassThru
}

function Find-DbBrowser {
    if ($DbBrowserPath) {
        if (!(Test-Path -LiteralPath $DbBrowserPath -PathType Leaf)) { throw "DB Browser executable not found: $DbBrowserPath" }
        return (Resolve-Path -LiteralPath $DbBrowserPath).Path
    }
    foreach ($name in 'DB Browser for SQLite.exe', 'sqlitebrowser.exe') {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
    }
    foreach ($base in $env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Programs')) {
        if (!$base) { continue }
        foreach ($name in 'DB Browser for SQLite.exe', 'sqlitebrowser.exe') {
            $candidate = Join-Path $base "DB Browser for SQLite\$name"
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
}

if (!(Test-Path -LiteralPath (Join-Path $backend '.env') -PathType Leaf)) {
    throw 'backend/.env is missing. Configure it using backend/.env.example before launching.'
}
$version = & $node --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^v(22\.(1[2-9]|[2-9][0-9]|[0-9]{3,})|24\.[0-9]+)\.') {
    throw "Node.js 22.12+ in the 22.x series or Node.js 24 is required. Found: $version"
}
foreach ($directory in $backend, $frontend) {
    Push-Location -LiteralPath $directory
    try {
        & $npm ls --depth=0 --silent | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Dependencies unavailable in $directory. Run npm ci there before launching." }
    } finally {
        Pop-Location
    }
}
$browser = Find-DbBrowser
Assert-FreePorts

Push-Location -LiteralPath $backend
try {
    $settingsJson = & $node --input-type=module -e "import { config } from './src/config/env.js'; console.log(JSON.stringify({ port: config.port, host: config.host, database: config.databasePath, environment: config.nodeEnv }));"
    if ($LASTEXITCODE -ne 0) { throw 'Backend configuration is invalid. Check backend/.env and inherited environment settings.' }
    $settings = ConvertFrom-Json $settingsJson
    if ($settings.environment.Trim() -ieq 'production') { throw 'The presentation launcher is disabled in production.' }
    if ($settings.port -ne 8080 -or $settings.host -ne '127.0.0.1') {
        throw 'This local demo requires PORT=8080 and HOST=127.0.0.1 (both defaults). Check backend/.env and inherited settings.'
    }
    Write-Host 'Preparing the persistent demo database...'
    & $npm run db:seed-demo
    if ($LASTEXITCODE -ne 0) { throw 'Demo seeding failed. Servers were not started.' }
} finally {
    Pop-Location
}
Assert-FreePorts

Write-Host 'Starting the Fastify backend on port 8080...'
$server = Start-DemoServer $backend 'npm.cmd run dev'
Wait-ForHttp "$backendUrl/api/health" 'Fastify' $server -Health

Write-Host 'Starting the React frontend on port 5173...'
$vite = Start-DemoServer $frontend '$env:VITE_USE_MOCKS = "false"; $env:API_PROXY_TARGET = "http://127.0.0.1:8080"; npm.cmd run dev -- --port 5173 --strictPort'
Wait-ForHttp $frontUrl 'Vite' $vite
Wait-ForHttp "${frontUrl}api/health" 'Vite API proxy' $vite -Health

Start-Process $frontUrl
if ($browser) {
    try {
        Start-Process -FilePath $browser -ArgumentList '--read-only', ('"{0}"' -f $settings.database)
        Write-Host "Opened DB Browser for SQLite (read-only): $($settings.database)"
    } catch {
        Write-Warning "Could not launch DB Browser. Open this file manually in read-only mode: $($settings.database)"
    }
} else {
    Write-Warning 'Install DB Browser for SQLite from https://sqlitebrowser.org/dl/ or run: winget install -e --id DBBrowserForSQLite.DBBrowserForSQLite'
    Write-Host "Open this database in read-only mode after installing: $($settings.database)"
}
Write-Host "CampusOS is ready at $frontUrl. To stop it, press Ctrl+C in each server window."
