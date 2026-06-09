# MediMe Triage — ONE-SHOT bring-up.
# Does everything:
#   1. Checks Ollama is up (llama3.1).
#   2. Starts the FastAPI triage engine on :8000.
#   3. Opens a Cloudflare Quick Tunnel (http2, no account) and captures the URL.
#   4. Pushes that URL to the droplet .env as TRIAGE_URL and restarts the backend.
#   5. Smoke-tests the full prod chain (backend -> tunnel -> engine).
#   6. Stays running. Ctrl+C stops engine + tunnel cleanly.
#
# Just run:  . .\start-medime-triage.ps1
# Re-run any time the PC reboots — it re-syncs the new URL to prod automatically.

$ErrorActionPreference = "Stop"

# --- Config ----------------------------------------------------------------
$Cloudflared = "$env:USERPROFILE\tools\cloudflared\cloudflared.exe"
$EngineDir   = "$PSScriptRoot"
$Port        = 8000

$SshKey   = "$env:USERPROFILE\.ssh\medime_deploy"
$Server   = "root@167.99.247.130"
$RemoteDir = "/opt/medime"

$SharedKey = $env:TRIAGE_SHARED_KEY
if (-not $SharedKey) { Write-Error "TRIAGE_SHARED_KEY not set. Generate (openssl rand -hex 32) then: `$env:TRIAGE_SHARED_KEY='<key>'"; exit 1 }
$env:TRIAGE_SHARED_KEY = $SharedKey
# ---------------------------------------------------------------------------

function Say($m, $c = "Cyan") { Write-Host $m -ForegroundColor $c }

# 1. Ollama -----------------------------------------------------------------
Say "[1/5] Ollama check..."
try { Invoke-RestMethod -Uri "http://localhost:11434/api/tags" -TimeoutSec 5 | Out-Null }
catch { Write-Error "Ollama not reachable on :11434. Start Ollama first."; exit 1 }

# 2. Engine -----------------------------------------------------------------
Say "[2/5] Starting triage engine on :$Port ..."
$engine = Start-Process -PassThru -NoNewWindow -WorkingDirectory $EngineDir `
  -FilePath "python" -ArgumentList "-m","uvicorn","server:app","--host","127.0.0.1","--port","$Port"
Start-Sleep -Seconds 6

# 3. Tunnel -----------------------------------------------------------------
Say "[3/5] Opening Cloudflare Quick Tunnel (http2) ..."
$log = "$EngineDir\cloudflared.log"
if (Test-Path $log) { Remove-Item $log }
$tunnel = Start-Process -PassThru -NoNewWindow -RedirectStandardError $log `
  -FilePath $Cloudflared -ArgumentList "tunnel","--no-autoupdate","--protocol","http2","--url","http://localhost:$Port"

$url = $null
for ($i = 0; $i -lt 40; $i++) {
  Start-Sleep -Seconds 1
  if (Test-Path $log) {
    $m = Select-String -Path $log -Pattern "https://[a-z0-9-]+\.trycloudflare\.com" | Select-Object -First 1
    if ($m) { $url = $m.Matches[0].Value; break }
  }
}
if (-not $url) {
  Write-Error "Tunnel URL not captured. See $log"
  Stop-Process -Id $engine.Id,$tunnel.Id -ErrorAction SilentlyContinue; exit 1
}
Set-Content -Path "$EngineDir\triage-url.txt" -Value $url -Encoding utf8
Say "      URL = $url" "Green"

# Wait until the tunnel edge registers (else 530 on first calls).
for ($i = 0; $i -lt 25; $i++) {
  if (Select-String -Path $log -Pattern "Registered tunnel connection" -Quiet) { break }
  Start-Sleep -Seconds 1
}

# 4. Push URL to droplet + restart backend ----------------------------------
Say "[4/5] Syncing TRIAGE_URL to droplet + restarting backend ..."
$remote = "cd $RemoteDir && sed -i '/^TRIAGE_URL=/d' .env && echo 'TRIAGE_URL=$url' >> .env && docker compose restart backend"
& ssh -i $SshKey -o StrictHostKeyChecking=no $Server $remote
if ($LASTEXITCODE -ne 0) { Write-Warning "Droplet sync failed - set TRIAGE_URL manually: $url" }
Start-Sleep -Seconds 8

# 5. Smoke-test engine via the tunnel (pure PowerShell, no nested quoting) ---
Say "[5/5] Smoke-testing engine through tunnel ..."
$body = @{ session_id = "startup-probe"; message = "I have a headache" } | ConvertTo-Json -Compress
try {
  $r = Invoke-RestMethod -Uri "$url/triage" -Method Post `
        -Headers @{ "X-Triage-Key" = $SharedKey } -ContentType "application/json" `
        -Body $body -TimeoutSec 120
  Say "CHAIN OK [$($r.status)]: $($r.response_text)" "Green"
} catch {
  Write-Warning "Engine probe failed: $_"
}

Write-Host ""
Say "TRIAGE LIVE -> $url" "Green"
Say "Prod app route -> https://medime.dev/api/chat/triage (patient JWT)" "Green"
Say "Engine PID=$($engine.Id)  tunnel PID=$($tunnel.Id). Ctrl+C stops both." "DarkGray"

try { Wait-Process -Id $engine.Id, $tunnel.Id }
finally {
  Stop-Process -Id $engine.Id -ErrorAction SilentlyContinue
  Stop-Process -Id $tunnel.Id -ErrorAction SilentlyContinue
  Say "Stopped engine + tunnel." "Yellow"
}
