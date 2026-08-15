[CmdletBinding()]
param(
    [switch]$ThreeButton,
    [string]$GowinHome = $env:GOWIN_HOME
)

$ErrorActionPreference = "Stop"
if ($null -ne (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue)) {
    $PSNativeCommandUseErrorActionPreference = $false
}
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Shared = Join-Path $Root "fpga\platform"

function Invoke-Python([string[]]$Arguments) {
    if (Get-Command py -ErrorAction SilentlyContinue) { & py -3 @Arguments }
    elseif (Get-Command python -ErrorAction SilentlyContinue) { & python @Arguments }
    elseif (Get-Command python3 -ErrorAction SilentlyContinue) { & python3 @Arguments }
    else { throw "Python 3 was not found." }
    if ($LASTEXITCODE -ne 0) { throw "Python command failed: $Arguments" }
}

if (-not $GowinHome) {
    $GwCommand = Get-Command gw_sh.exe -ErrorAction SilentlyContinue
    if ($GwCommand) {
        $GowinHome = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $GwCommand.Source))
    } else {
        throw "Set GOWIN_HOME to the Gowin EDA directory containing IDE\bin\gw_sh.exe."
    }
}

$GwSh = Join-Path $GowinHome "IDE\bin\gw_sh.exe"
if (-not (Test-Path $GwSh)) { throw "gw_sh.exe was not found at $GwSh" }

$BuildName = if ($ThreeButton) { "gowin_world_ic_cup_3btn" } else { "gowin_world_ic_cup" }
$ProjectName = if ($ThreeButton) { "world_ic_cup_3btn" } else { "world_ic_cup" }
$TopModule = if ($ThreeButton) { "top_3btn" } else { "top" }
$SourceStage = Join-Path $Root "build\${BuildName}_src"
$ProjectDir = Join-Path $Root "build\$BuildName"
$Assets = (Join-Path $Root "fpga\src\assets").Replace("\", "/")

Invoke-Python @((Join-Path $Root "fpga\tools\build_font5x7.py"))
Invoke-Python @((Join-Path $Root "fpga\tools\build_message_rows.py"))
Invoke-Python @((Join-Path $Root "fpga\tools\build_pet_palette.py"))

foreach ($Generated in @($SourceStage, $ProjectDir)) {
    if (Test-Path $Generated) { Remove-Item -LiteralPath $Generated -Recurse -Force }
    New-Item -ItemType Directory -Path $Generated -Force | Out-Null
}
Copy-Item -LiteralPath (Join-Path $Root "fpga\src") -Destination $SourceStage -Recurse
$StagedSrc = Join-Path $SourceStage "src"

$Utf8NoBom = New-Object Text.UTF8Encoding($false)
Get-ChildItem -LiteralPath $StagedSrc -Recurse -Filter "*.v" | ForEach-Object {
    $Text = [IO.File]::ReadAllText($_.FullName)
    $Text = $Text.Replace('"fpga/src/assets/', '"' + $Assets + '/')
    [IO.File]::WriteAllText($_.FullName, $Text, $Utf8NoBom)
}

function TclPath([string]$Path) { return $Path.Replace("\", "/") }
$Files = Get-ChildItem -LiteralPath $StagedSrc -Recurse -File | Where-Object {
    $_.Extension -in @(".v", ".vh")
} | Sort-Object FullName | ForEach-Object { $_.FullName }
$Files += @(
    (Join-Path $Shared "common\reset_sync.v"),
    (Join-Path $Shared "common\ff_sync.v"),
    (Join-Path $Shared "common\debounce5.v"),
    (Join-Path $Shared "common\bin2bcd_seq.v"),
    (Join-Path $Shared "hdmi\tmds_encoder.v"),
    (Join-Path $Shared "hdmi\tmds_tx.v"),
    (Join-Path $Shared "ip\gowin_pllvr.v"),
    (Join-Path $Shared "ip\gowin_clkdiv.v"),
    (Join-Path $Root "fpga\src\coinfall.cst"),
    (Join-Path $Root "fpga\src\coinfall.sdc")
)

$TclLines = @(
    "create_project -name $ProjectName -dir `"$(TclPath $ProjectDir)`" -pn `"GW1NSR-LV4CQN48PC6/I5`" -force",
    "set_device -name GW1NSR-4C `"GW1NSR-LV4CQN48PC6/I5`""
)
$TclLines += $Files | ForEach-Object { "add_file `"$(TclPath $_)`"" }
$TclLines += @(
    "set_option -output_base_name $ProjectName",
    "set_option -top_module $TopModule",
    "set_option -verilog_std v2001",
    "set_option -frequency 30",
    "set_option -place_option 2",
    "set_option -route_option 1",
    "set_option -correct_hold_violation 0",
    "run all",
    "run close"
)
$TclFile = Join-Path $ProjectDir "build.tcl"
[IO.File]::WriteAllLines($TclFile, $TclLines, $Utf8NoBom)

$TclText = [IO.File]::ReadAllText($TclFile)
Push-Location $ProjectDir
try {
    $GowinOutput = @($TclText | & $GwSh | ForEach-Object { $_.ToString() })
    $GowinExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
if ($GowinOutput) { $GowinOutput | ForEach-Object { Write-Host $_ } }
$HasGowinError = $GowinOutput | Select-String -Pattern '\bERROR\s*\(' -Quiet
if ($GowinExitCode -ne 0 -or $HasGowinError) { throw "Gowin build failed" }

$Bitstream = Join-Path $ProjectDir "impl\pnr\$ProjectName.fs"
if (-not (Test-Path $Bitstream)) { throw "Bitstream was not generated: $Bitstream" }
Invoke-Python @((Join-Path $Root "fpga\tools\report_summary.py"), $ProjectDir)
Write-Host "Built: $Bitstream"
