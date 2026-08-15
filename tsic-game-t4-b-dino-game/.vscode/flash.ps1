[CmdletBinding()]
param(
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun,
    [string]$ConfirmFlash
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

try {
    Write-Host "This task permanently replaces the board's embedded Flash image." -ForegroundColor Yellow
    if (-not [string]::IsNullOrWhiteSpace($ConfirmFlash) -and
        $ConfirmFlash -cne "FLASH T4-B DINO") {
        throw "Flash programming cancelled. Exact confirmation was not entered."
    }

    & (Join-Path $PSScriptRoot "build-dino.ps1") `
        -GowinHome $GowinHome `
        -DryRun:$DryRun

    if ([string]::IsNullOrWhiteSpace($ConfirmFlash)) {
        $ConfirmFlash = Read-Host "Type exactly FLASH T4-B DINO to continue"
    }
    if ($ConfirmFlash -cne "FLASH T4-B DINO") {
        throw "Flash programming cancelled. Exact confirmation was not entered."
    }

    & (Join-Path $PSScriptRoot "program-dino.ps1") `
        -Mode Flash `
        -GowinHome $GowinHome `
        -ConfirmFlash $ConfirmFlash `
        -DryRun:$DryRun

    Write-Host ""
    Write-Host "PASS: Persistent Flash task completed." -ForegroundColor Green
    Write-Host "Next: Run Task -> monitor to open Windows Camera."
}
catch {
    Write-Host ""
    Write-Host "FLASH FAILED: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
