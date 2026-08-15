[CmdletBinding()]
param(
    [switch]$UsePrebuilt,
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))

try {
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
        -Mode SRAM `
        -Bitstream $Bitstream `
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
