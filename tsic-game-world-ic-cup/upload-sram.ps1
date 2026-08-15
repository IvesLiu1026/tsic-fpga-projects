[CmdletBinding()]
param(
    [string]$Bitstream,
    [string]$GowinHome = $env:GOWIN_HOME
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Bitstream) {
    $Bitstream = Join-Path $Root "build\gowin_world_ic_cup_3btn\impl\pnr\world_ic_cup_3btn.fs"
}
$Bitstream = (Resolve-Path -LiteralPath $Bitstream).Path

$ProgrammerCommand = Get-Command programmer_cli.exe -ErrorAction SilentlyContinue
$ProgrammerPath = if ($ProgrammerCommand) { $ProgrammerCommand.Source } else { $null }
if (-not $ProgrammerPath -and $GowinHome) {
    $Candidate = Join-Path $GowinHome "Programmer\bin\programmer_cli.exe"
    if (Test-Path $Candidate) { $ProgrammerPath = $Candidate }
}
if (-not $ProgrammerPath) {
    throw "programmer_cli.exe was not found. Set GOWIN_HOME or add Gowin Programmer\bin to PATH."
}

Write-Host "SRAM-only upload: $Bitstream"
Write-Host "This command never writes external or internal Flash."
& $ProgrammerPath --device GW1NSR-4C --run 2 --fsFile $Bitstream
if ($LASTEXITCODE -ne 0) { throw "Gowin SRAM Program failed" }
Write-Host "PASS: World IC Cup three-button bitstream loaded into SRAM"
