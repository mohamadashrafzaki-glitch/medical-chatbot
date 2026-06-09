# MediMe Triage Engine — PC host launcher (Cloudflare NAMED Tunnel)
# Stable hostname: https://triage.medime.dev  (never rotates)
# Starts FastAPI triage engine (:8000) + named cloudflared connector via token.
# Ollama (llama3.1) must already be running on localhost:11434.
#
# One-time setup already done via API:
#   - zone medime.dev on Cloudflare
#   - tunnel "medime-triage" (id in tunnel-id.txt)
#   - ingress triage.medime.dev -> http://localhost:8000
#   - DNS CNAME triage.medime.dev -> <tunnel>.cfargotunnel.com (proxied)
#   - run token saved to ~/.medime_triage_tunnel_token
# Backend .env: TRIAGE_URL=https://triage.medime.dev  (set once, permanent)

$ErrorActionPreference = "Stop"

$Cloudflared = "$env:USERPROFILE\tools\cloudflared\cloudflared.exe"
$EngineDir   = "$PSScriptRoot"
$Port        = 8000
$TokenFile   = "$env:USERPROFILE\.medime_triage_tunnel_token"

$SharedKey = $env:TRIAGE_SHARED_KEY
if (-not $SharedKey) { Write-Error "TRIAGE_SHARED_KEY not set. `$env:TRIAGE_SHARED_KEY='<key>'"; exit 1 }
$env:TRIAGE_SHARED_KEY = $SharedKey

if (-not (Test-Path $TokenFile)) { Write-Error "Tunnel token missing: $TokenFile"; exit 1 }
$TunnelToken = (Get-Content -Raw $TokenFile).Trim()
if (-not $TunnelToken) { Write-Error "Tunnel token file empty: $TokenFile"; exit 1 }

Write-Host "Ollama check..." -ForegroundColor Cyan
try { Invoke-RestMethod -Uri "http://localhost:11434/api/tags" -TimeoutSec 5 | Out-Null }
catch { Write-Error "Ollama not reachable on :11434. Start Ollama first."; exit 1 }

Write-Host "Starting triage engine on :$Port ..." -ForegroundColor Cyan
$engine = Start-Process -PassThru -NoNewWindow -WorkingDirectory $EngineDir `
  -FilePath "python" -ArgumentList "-m","uvicorn","server:app","--host","127.0.0.1","--port","$Port"
Start-Sleep -Seconds 6

Write-Host "Starting NAMED Cloudflare tunnel (triage.medime.dev) ..." -ForegroundColor Cyan
$log = "$EngineDir\cloudflared-named.log"
if (Test-Path $log) { Remove-Item $log }
# http2: QUIC (UDP) often throttled on home/ISP networks -> tunnel flaps (530).
$tunnel = Start-Process -PassThru -NoNewWindow -RedirectStandardError $log `
  -FilePath $Cloudflared -ArgumentList "tunnel","--no-autoupdate","--protocol","http2","run","--token",$TunnelToken

Start-Sleep -Seconds 6
Write-Host ""
Write-Host "TRIAGE LIVE -> https://triage.medime.dev/triage" -ForegroundColor Green
Write-Host "Health      -> https://triage.medime.dev/health" -ForegroundColor Green
Write-Host "Backend TRIAGE_URL stays https://triage.medime.dev (no resync needed)" -ForegroundColor Yellow
Write-Host "Engine PID=$($engine.Id)  tunnel PID=$($tunnel.Id). Ctrl+C stops both." -ForegroundColor DarkGray

try { Wait-Process -Id $engine.Id, $tunnel.Id }
finally {
  Stop-Process -Id $engine.Id -ErrorAction SilentlyContinue
  Stop-Process -Id $tunnel.Id -ErrorAction SilentlyContinue
}
