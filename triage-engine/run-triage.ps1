# MediMe Triage Engine — PC host launcher (Cloudflare Quick Tunnel, no account)
# Starts the FastAPI triage engine + a free Cloudflare Quick Tunnel.
# Ollama (llama3.1) must already be running on localhost:11434.
#
# The tunnel URL is RANDOM each run (https://<rand>.trycloudflare.com). The
# script prints it and writes it to triage-url.txt. Set that URL as TRIAGE_URL
# on the backend after each (re)start. Keep this window open = tunnel stays up.

$ErrorActionPreference = "Stop"

$Cloudflared = "$env:USERPROFILE\tools\cloudflared\cloudflared.exe"
$EngineDir   = "$PSScriptRoot"
$Port        = 8000

$SharedKey = $env:TRIAGE_SHARED_KEY
if (-not $SharedKey) { Write-Error "TRIAGE_SHARED_KEY not set. Generate (openssl rand -hex 32) then: `$env:TRIAGE_SHARED_KEY='<key>'"; exit 1 }
$env:TRIAGE_SHARED_KEY = $SharedKey

Write-Host "Ollama check..." -ForegroundColor Cyan
try { Invoke-RestMethod -Uri "http://localhost:11434/api/tags" -TimeoutSec 5 | Out-Null }
catch { Write-Error "Ollama not reachable on :11434. Start Ollama first."; exit 1 }

Write-Host "Starting triage engine on :$Port ..." -ForegroundColor Cyan
$engine = Start-Process -PassThru -NoNewWindow -WorkingDirectory $EngineDir `
  -FilePath "python" -ArgumentList "-m","uvicorn","server:app","--host","127.0.0.1","--port","$Port"
Start-Sleep -Seconds 6

Write-Host "Opening Cloudflare Quick Tunnel ..." -ForegroundColor Cyan
$log = "$EngineDir\cloudflared.log"
if (Test-Path $log) { Remove-Item $log }
# --protocol http2: QUIC (UDP) is often throttled on home/ISP networks, causing
# the tunnel to flap and origin to unregister (HTTP 530). TCP/http2 is steadier.
$tunnel = Start-Process -PassThru -NoNewWindow -RedirectStandardError $log `
  -FilePath $Cloudflared -ArgumentList "tunnel","--no-autoupdate","--protocol","http2","--url","http://localhost:$Port"

# Wait for the trycloudflare URL to appear in the log.
$url = $null
for ($i = 0; $i -lt 30; $i++) {
  Start-Sleep -Seconds 1
  if (Test-Path $log) {
    $m = Select-String -Path $log -Pattern "https://[a-z0-9-]+\.trycloudflare\.com" | Select-Object -First 1
    if ($m) { $url = $m.Matches[0].Value; break }
  }
}

if (-not $url) {
  Write-Error "Tunnel URL not captured. Check $log"
  Stop-Process -Id $engine.Id -ErrorAction SilentlyContinue
  Stop-Process -Id $tunnel.Id -ErrorAction SilentlyContinue
  exit 1
}

Set-Content -Path "$EngineDir\triage-url.txt" -Value $url -Encoding utf8
Write-Host ""
Write-Host "TRIAGE LIVE -> $url/triage" -ForegroundColor Green
Write-Host "Health      -> $url/health" -ForegroundColor Green
Write-Host "Set backend TRIAGE_URL=$url" -ForegroundColor Yellow
Write-Host "Engine PID=$($engine.Id)  tunnel PID=$($tunnel.Id). Ctrl+C stops both." -ForegroundColor DarkGray

try { Wait-Process -Id $engine.Id, $tunnel.Id }
finally {
  Stop-Process -Id $engine.Id -ErrorAction SilentlyContinue
  Stop-Process -Id $tunnel.Id -ErrorAction SilentlyContinue
}
