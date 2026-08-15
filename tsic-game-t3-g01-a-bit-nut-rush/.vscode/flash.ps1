[CmdletBinding()]
param(
    [switch]$UsePrebuilt,
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun,
    [string]$ConfirmFlash
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))

try {
    Write-Host "This task permanently replaces the board's embedded Flash image." -ForegroundColor Yellow
    if ([string]::IsNullOrWhiteSpace($ConfirmFlash)) {
        if ($DryRun) {
            $ConfirmFlash = "FLASH T3-A"
        }
        else {
            $ConfirmFlash = Read-Host "Type exactly FLASH T3-A to continue"
        }
    }
    if ($ConfirmFlash -cne "FLASH T3-A") {
        throw "Flash programming cancelled."
    }

    if ($UsePrebuilt) {
        $Bitstream = Join-Path $Root "prebuilt\bit_nut.fs"
        Write-Host "Using the included verified production bitstream."
    }
    else {
        & (Join-Path $PSScriptRoot "build-bit-nut.ps1") `
            -Profile 3btn `
            -GowinHome $GowinHome `
            -DryRun:$DryRun
        if ($DryRun) {
            $Bitstream = Join-Path $Root "prebuilt\bit_nut.fs"
        }
        else {
            $Bitstream = Join-Path $Root (
                "build\gowin_bit_nut_windows\impl\pnr\bit_nut.fs"
            )
        }
    }

    & (Join-Path $PSScriptRoot "program-bit-nut.ps1") `
        -Mode Flash `
        -Bitstream $Bitstream `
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
