# Installs a freshly built runner exe and proves the server is back before it ends.
# Usage: swap-runner.ps1 CONFIG.json   (run after `cargo build --release`)
param([Parameter(Mandatory)][string]$Config)
$ErrorActionPreference = 'Stop'
$src = Join-Path $PSScriptRoot '..\target\release\agent-pr-runner.exe'
$cfg = Get-Content $Config -Raw | ConvertFrom-Json
$queue = $cfg.queue_dir
$dest = Join-Path (Split-Path (Split-Path $Config)) 'agent-pr-runner.exe'
if (Get-ChildItem $queue -Filter '*.processing.json') { throw 'a request is running; swap later' }
$beat = Join-Path $queue 'serve.json'
if (Test-Path $beat) { $old = (Get-Content $beat -Raw | ConvertFrom-Json).pid; Stop-Process -Id $old -Force -ErrorAction SilentlyContinue; Start-Sleep 1 }
Copy-Item $dest "$dest.previous" -Force
Copy-Item $src $dest -Force
Start-Process $dest -ArgumentList 'serve', "`"$Config`"", '--idle-exit', '15' -WindowStyle Hidden
for ($i = 0; $i -lt 30; $i++) {
  Start-Sleep 1
  if (Test-Path $beat) {
    $b = Get-Content $beat -Raw | ConvertFrom-Json
    if ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $b.beat -le 30 -and (Get-Process -Id $b.pid -ErrorAction SilentlyContinue)) { "server back, pid $($b.pid)"; exit 0 }
  }
}
throw 'the server did not come back after the swap'
