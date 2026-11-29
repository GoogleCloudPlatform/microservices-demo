# SmartOps - mesures de depart (J1 / J3)
# Usage (depuis la racine du depot, dans PowerShell) :
#   powershell -ExecutionPolicy Bypass -File scripts\measure.ps1
# Attention : reconstruit TOUT sans cache. A lancer quand l'application fonctionne deja.

$ErrorActionPreference = "Stop"
$env:COMPOSE_PARALLEL_LIMIT = 2
$out = "docs\baseline"
New-Item -ItemType Directory -Force $out | Out-Null

Write-Host "== Arret de l'application en cours =="
docker compose down -v

Write-Host "== Build sans cache =="
$t = Measure-Command { docker compose build --no-cache | Out-Host }
"Duree du build : $([int]$t.TotalSeconds) s" | Tee-Object -FilePath "$out\build-time.txt"

Write-Host "== Demarrage =="
$timeout = 300   # secondes max d'attente
$t = Measure-Command {
    docker compose up -d | Out-Host
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $ok = $false
    while (-not $ok -and $sw.Elapsed.TotalSeconds -lt $timeout) {
        Start-Sleep -Seconds 2
        try { $ok = (Invoke-WebRequest http://localhost:8080 -UseBasicParsing -TimeoutSec 5).StatusCode -eq 200 }
        catch { $ok = $false }
    }
    if (-not $ok) { Write-Warning "Le frontend ne repond pas apres $timeout s" }
}
"Frontend pret apres : $([int]$t.TotalSeconds) s" | Tee-Object -FilePath "$out\startup-time.txt"

Write-Host "== Taille des images =="
docker images --format "table {{.Repository}}`t{{.Tag}}`t{{.Size}}" |
    Where-Object { $_ -match "REPOSITORY|smartops" } |
    Out-File -Encoding utf8 "$out\images-size.txt"
Get-Content "$out\images-size.txt"

Write-Host "== RAM (apres 20 s de stabilisation) =="
Start-Sleep -Seconds 20
docker stats --no-stream | Out-File -Encoding utf8 "$out\stats-ram.txt"
Get-Content "$out\stats-ram.txt"

Write-Host "`nMesures enregistrees dans $out"