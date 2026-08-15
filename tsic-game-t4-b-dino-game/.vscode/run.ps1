[CmdletBinding()]
param(
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

try {
    & (Join-Path $PSScriptRoot "build-dino.ps1") `
        -GowinHome $GowinHome `
        -DryRun:$DryRun

    & (Join-Path $PSScriptRoot "program-dino.ps1") `
        -Mode SRAM `
        -GowinHome $GowinHome `
        -DryRun:$DryRun

    Write-Host ""
    Write-Host "PASS: Build/SRAM Run Task completed." -ForegroundColor Green
    Write-Host "Next: Run Task -> monitor to open Windows Camera."
}
catch {
    Write-Host ""
    Write-Host "RUN FAILED: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
