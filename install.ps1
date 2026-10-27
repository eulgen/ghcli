# ==============================================================================
# install.ps1 - Installateur Windows PowerShell natif pour ship
# Responsabilité : Déployer le lanceur ship dans le PATH Windows (CMD & PowerShell).
# ==============================================================================

Write-Host "=== Installation de ship pour Windows ===" -ForegroundColor Cyan

# 1. Vérification de Git Bash
$gitBash = Get-Command "bash.exe" -ErrorAction SilentlyContinue
if (-not $gitBash) {
    $defaultGitPath = "C:\Program Files\Git\bin\bash.exe"
    if (Test-Path $defaultGitPath) {
        $bashExe = $defaultGitPath
    } else {
        Write-Warning "Git for Windows n'a pas été détecté."
        Write-Host "Veuillez installer Git for Windows depuis https://gitforwindows.org/" -ForegroundColor Yellow
        exit 1
    }
} else {
    $bashExe = $gitBash.Source
}

Write-Host "[OK] Git Bash détecté : $bashExe" -ForegroundColor Green

# 2. Répertoire d'installation cible
$targetDir = Join-Path $env:USERPROFILE "bin"
if (-not (Test-Path $targetDir)) {
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceScript = Join-Path $scriptDir "bin\ship"

# 3. Création des fichiers relais ship.cmd et ghcli.cmd (rétrocompatibilité)
$cmdContent = @"
@echo off
"$bashExe" "$($sourceScript -replace '\\', '/')" %*
"@

$shipCmdPath = Join-Path $targetDir "ship.cmd"
Set-Content -Path $shipCmdPath -Value $cmdContent -Encoding ASCII
Write-Host "[OK] Relais Windows principal créé : $shipCmdPath" -ForegroundColor Green

$ghcliCmdPath = Join-Path $targetDir "ghcli.cmd"
Set-Content -Path $ghcliCmdPath -Value $cmdContent -Encoding ASCII
Write-Host "[OK] Relais de compatibilité créé : $ghcliCmdPath" -ForegroundColor Green

# 4. Vérification et ajout au PATH utilisateur
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*$targetDir*") {
    $newUserPath = "$userPath;$targetDir"
    [Environment]::SetEnvironmentVariable("Path", $newUserPath, "User")
    Write-Host "[OK] Répertoire $targetDir ajouté à votre PATH utilisateur Windows." -ForegroundColor Green
    Write-Host "[!] Veuillez redémarrer votre terminal PowerShell/CMD pour charger le nouveau PATH." -ForegroundColor Yellow
} else {
    Write-Host "[OK] $targetDir est déjà présent dans votre PATH." -ForegroundColor Green
}

Write-Host "=== Installation terminée avec succès ! ===" -ForegroundColor Cyan
Write-Host "Tapez 'ship help' pour tester."
