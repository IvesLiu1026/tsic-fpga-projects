[CmdletBinding()]
param(
    [ValidateSet("SRAM", "Flash")]
    [string]$Mode = "SRAM",
    [string]$Bitstream,
    [string]$GowinHome = $env:GOWIN_HOME,
    [string]$ConfirmFlash,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "bit-nut-common.ps1")

if ([string]::IsNullOrWhiteSpace($Bitstream)) {
    $Bitstream = Join-Path $script:BitNutRoot (
        "build\gowin_bit_nut_windows\impl\pnr\bit_nut.fs"
    )
}
if (-not (Test-Path -LiteralPath $Bitstream -PathType Leaf)) {
    throw "Bitstream not found: $Bitstream"
}
$ResolvedBitstream = [System.IO.Path]::GetFullPath($Bitstream)
if ((Get-Item -LiteralPath $ResolvedBitstream).Length -le 0) {
    throw "Bitstream is empty: $ResolvedBitstream"
}

if ($Mode -eq "Flash") {
    if ($ConfirmFlash -cne "FLASH T3-A") {
        throw "Flash programming was cancelled. Exact confirmation 'FLASH T3-A' is required."
    }
    $RunMode = "6"
    Write-BitNutStep "Persistent embedded Flash program"
    Write-Host "WARNING: This changes what the board boots after power cycling." -ForegroundColor Yellow
}
else {
    $RunMode = "2"
    Write-BitNutStep "Volatile SRAM program"
    Write-Host "Power cycling restores the existing Flash image."
}

$BitstreamSha = Get-BitNutSha256 $ResolvedBitstream
Write-Host "Bitstream: $ResolvedBitstream"
Write-Host "SHA-256:   $BitstreamSha"

$ProgrammerArguments = @(
    "--device", $script:BitNutDevice,
    "--run", $RunMode,
    "--fsFile", $ResolvedBitstream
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

$Programmer = Resolve-BitNutGowinTool "programmer_cli.exe" $GowinHome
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
    throw "Gowin $Mode programming failed with exit code $ProgrammerExitCode."
}
if ($Mode -eq "SRAM" -and -not $HasFinished) {
    throw "SRAM programming did not report 'Finished.'."
}
if ($Mode -eq "Flash" -and -not ($HasFinished -and $HasVerifySuccess)) {
    throw "Flash programming did not report both 'Verify Success' and 'Finished.'."
}

Write-Host "PASS: BIT NUT RUSH programmed to $Mode." -ForegroundColor Green
