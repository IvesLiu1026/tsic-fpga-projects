[CmdletBinding()]
param(
    [ValidateSet("SRAM", "Flash")]
    [string]$Mode = "SRAM",
    [string]$GowinHome = $env:GOWIN_HOME,
    [string]$ConfirmFlash,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "dino-windows-common.ps1")

if ($Mode -eq "Flash") {
    if ($ConfirmFlash -cne "FLASH T4-B DINO") {
        throw "Flash programming was cancelled. Exact confirmation 'FLASH T4-B DINO' is required."
    }
    $RunMode = "6"
    Write-DinoStep "Persistent embedded Flash program"
    Write-Host "WARNING: This changes what the board boots after power cycling." -ForegroundColor Yellow
}
else {
    $RunMode = "2"
    Write-DinoStep "Volatile SRAM program"
    Write-Host "Power cycling restores the existing Flash image."
}

$HasBitstream = Test-Path -LiteralPath $script:DinoBitstream -PathType Leaf
if (-not $HasBitstream -and -not $DryRun) {
    throw "The fixed bitstream was not found: $script:DinoBitstream"
}
if ($HasBitstream -and (Get-Item -LiteralPath $script:DinoBitstream).Length -le 0) {
    throw "Bitstream is empty: $script:DinoBitstream"
}

Write-Host "Bitstream: $script:DinoBitstream"
if ($HasBitstream) {
    $BitstreamSha = Get-DinoSha256 $script:DinoBitstream
    Write-Host "SHA-256:   $BitstreamSha"
    if (-not $DryRun) {
        $BoundBitstreamSha = Assert-DinoBuildBinding
        if ($BoundBitstreamSha -ne $BitstreamSha) {
            throw "Build-binding checksum changed unexpectedly."
        }
        Write-Host "Build binding: current root source and bitstream verified."
    }
}
else {
    Write-Host "SHA-256:   unavailable until the dry-run plan is built"
}

$ProgrammerArguments = @(
    "--device", $script:DinoDevice,
    "--run", $RunMode,
    "--fsFile", $script:DinoBitstream
)
if ($DryRun) {
    $DisplayArguments = @(
        $ProgrammerArguments | ForEach-Object {
            if ($_ -match '\s') { '"' + $_ + '"' } else { $_ }
        }
    )
    Write-Host ("DRY RUN: programmer_cli.exe " + ($DisplayArguments -join " "))
    Write-Host "DRY RUN: Board memory was not changed." -ForegroundColor Yellow
    return
}

$Programmer = Resolve-DinoGowinTool "programmer_cli.exe" $GowinHome
Write-Host "Programmer: $Programmer"
$ProgrammerOutput = New-Object System.Collections.Generic.List[string]

& $Programmer @ProgrammerArguments 2>&1 | ForEach-Object {
    $Line = [string]$_
    Write-Host $Line
    $ProgrammerOutput.Add($Line)
}
$ProgrammerExitCode = $LASTEXITCODE
$ProgrammerText = $ProgrammerOutput.ToArray() -join [Environment]::NewLine

$HasFailure = $ProgrammerText -match '(?i)\bERROR\s*[:(]|\bFailed\b|\bFailure\b'
$Has100 = $ProgrammerText -match '100%'
$HasFinished = $ProgrammerText -match '(?i)\bFinished\.'
$HasVerifySuccess = $ProgrammerText -match '(?i)\bVerify Success\b'

if ($ProgrammerExitCode -ne 0 -or $HasFailure -or -not $Has100) {
    throw "Gowin $Mode programming failed with exit code $ProgrammerExitCode or did not report 100%."
}
if ($Mode -eq "SRAM" -and -not $HasFinished) {
    throw "SRAM programming did not report 'Finished.'."
}
if ($Mode -eq "Flash" -and -not ($HasFinished -and $HasVerifySuccess)) {
    throw "Flash programming did not report both 'Verify Success' and 'Finished.'."
}

Write-Host "PASS: T4-B Dino programmed to $Mode." -ForegroundColor Green
