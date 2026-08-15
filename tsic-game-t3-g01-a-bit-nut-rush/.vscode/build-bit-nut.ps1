[CmdletBinding()]
param(
    [ValidateSet("3btn", "5btn")]
    [string]$Profile = "3btn",
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "bit-nut-common.ps1")

$ProjectName = "bit_nut"
if ($Profile -eq "3btn") {
    $TopModule = "top"
    $ConstraintRelative = "fpga\src\bit_nut.cst"
    $BuildName = "gowin_bit_nut_windows"
}
else {
    $TopModule = "top_5btn"
    $ConstraintRelative = "fpga\src\bit_nut_5btn.cst"
    $BuildName = "gowin_bit_nut_windows_5btn"
}
if ($DryRun) {
    $BuildName = "${BuildName}_dryrun"
}

$BuildDirectory = Join-Path $script:BitNutRoot "build\$BuildName"
Assert-BitNutBuildDirectory $BuildDirectory

Write-BitNutStep "Checking self-contained FPGA assets"
Assert-BitNutAssets

$RequiredInputs = @(
    (Join-Path $script:BitNutRoot $ConstraintRelative),
    (Join-Path $script:BitNutRoot "fpga\src\bit_nut.sdc"),
    (Join-Path $script:BitNutRoot "fpga\src\video\bit_nut_sprite_overlay.v")
)
foreach ($RequiredInput in $RequiredInputs) {
    if (-not (Test-Path -LiteralPath $RequiredInput -PathType Leaf)) {
        throw "Required build input is missing: $RequiredInput"
    }
}

if (Test-Path -LiteralPath $BuildDirectory) {
    Remove-Item -LiteralPath $BuildDirectory -Recurse -Force
}
New-Item -ItemType Directory -Path $BuildDirectory -Force | Out-Null

$StagedSourceDirectory = Join-Path $BuildDirectory "staged-src"
New-Item -ItemType Directory -Path $StagedSourceDirectory -Force | Out-Null
$OverlaySource = Join-Path $script:BitNutRoot "fpga\src\video\bit_nut_sprite_overlay.v"
$OverlayStaged = Join-Path $StagedSourceDirectory "bit_nut_sprite_overlay.v"
$OverlayContent = [System.IO.File]::ReadAllText($OverlaySource)

$AssetReplacements = [ordered]@{
    "fpga/src/assets/bit_nut_squirrel_8x32_4bpp.mem" =
        (Join-Path $script:BitNutRoot "fpga\src\assets\bit_nut_squirrel_8x32_4bpp.mem")
    "fpga/src/assets/bit_nut_items_16x16_4bpp.mem" =
        (Join-Path $script:BitNutRoot "fpga\src\assets\bit_nut_items_16x16_4bpp.mem")
    "fpga/src/assets/bit_nut_obstacles_4x32_4bpp.mem" =
        (Join-Path $script:BitNutRoot "fpga\src\assets\bit_nut_obstacles_4x32_4bpp.mem")
}
foreach ($RelativeAsset in $AssetReplacements.Keys) {
    if (-not $OverlayContent.Contains($RelativeAsset)) {
        throw "Sprite overlay does not contain expected asset reference: $RelativeAsset"
    }
    $AbsoluteAsset = ConvertTo-BitNutForwardPath $AssetReplacements[$RelativeAsset]
    $OverlayContent = $OverlayContent.Replace($RelativeAsset, $AbsoluteAsset)
}
Write-BitNutUtf8NoBom $OverlayStaged $OverlayContent

$SourceRoots = @(
    (Join-Path $script:BitNutRoot "fpga\platform"),
    (Join-Path $script:BitNutRoot "fpga\src")
)
$SourceFiles = @(
    Get-ChildItem -LiteralPath $SourceRoots -Recurse -File |
        Where-Object { $_.Extension -eq ".v" -or $_.Extension -eq ".vh" } |
        Sort-Object FullName
)
if ($SourceFiles.Count -eq 0) {
    throw "No Verilog source files were found."
}

$TclLines = New-Object System.Collections.Generic.List[string]
$TclBuildDirectory = ConvertTo-BitNutTclPath $BuildDirectory
$TclLines.Add(
    "create_project -name $ProjectName -dir `"$TclBuildDirectory`" -pn `"$script:BitNutPart`" -device_version $script:BitNutDeviceVersion -force"
)
$TclLines.Add(
    "set_device -device_version $script:BitNutDeviceVersion `"$script:BitNutPart`""
)
foreach ($SourceFile in $SourceFiles) {
    $SourceToAdd = $SourceFile.FullName
    if ([System.IO.Path]::GetFullPath($SourceFile.FullName) -eq
        [System.IO.Path]::GetFullPath($OverlaySource)) {
        $SourceToAdd = $OverlayStaged
    }
    $TclSource = ConvertTo-BitNutTclPath $SourceToAdd
    $TclLines.Add("add_file `"$TclSource`"")
}
$TclConstraint = ConvertTo-BitNutTclPath (
    Join-Path $script:BitNutRoot $ConstraintRelative
)
$TclSdc = ConvertTo-BitNutTclPath (
    Join-Path $script:BitNutRoot "fpga\src\bit_nut.sdc"
)
$TclLines.Add("add_file `"$TclConstraint`"")
$TclLines.Add("add_file `"$TclSdc`"")
$TclLines.Add("set_option -output_base_name $ProjectName")
$TclLines.Add("set_option -top_module $TopModule")
$TclLines.Add("set_option -verilog_std v2001")
$TclLines.Add("set_option -frequency 30")
$TclLines.Add("set_option -place_option 1")
$TclLines.Add("set_option -route_option 1")
$TclLines.Add("set_option -correct_hold_violation 0")
$TclLines.Add("run all")
$TclLines.Add("run close")

$TclPath = Join-Path $BuildDirectory "bit_nut-build.tcl"
$TclContent = ($TclLines.ToArray() -join [Environment]::NewLine) +
    [Environment]::NewLine
Write-BitNutUtf8NoBom $TclPath $TclContent

Write-Host "Profile:       $Profile"
Write-Host "Top module:    $TopModule"
Write-Host "Part:          $script:BitNutPart"
Write-Host "Device version: $script:BitNutDeviceVersion"
Write-Host "Verilog files: $($SourceFiles.Count)"
Write-Host "Build folder:  $BuildDirectory"
Write-Host "Tcl plan:      $TclPath"

if ($DryRun) {
    Write-Host "DRY RUN: Gowin was not started." -ForegroundColor Yellow
    Write-Host "PASS: portable build plan generated."
    return
}

$GwSh = Resolve-BitNutGowinTool "gw_sh.exe" $GowinHome
Write-BitNutStep "Building BIT NUT RUSH with Gowin"
Write-Host "Gowin shell: $GwSh"

$GowinOutput = New-Object System.Collections.Generic.List[string]
Push-Location $BuildDirectory
try {
    $TclContent | & $GwSh 2>&1 | ForEach-Object {
        $Line = [string]$_
        Write-Host $Line
        $GowinOutput.Add($Line)
    }
    $GowinExitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}

$GowinText = $GowinOutput.ToArray() -join [Environment]::NewLine
if ($GowinExitCode -ne 0 -or
    $GowinText -match '(?i)\bERROR\s*[:(]|\bFailed\b|Cannot open file') {
    throw "Gowin build failed with exit code $GowinExitCode."
}

$Bitstream = Join-Path $BuildDirectory "impl\pnr\bit_nut.fs"
if (-not (Test-Path -LiteralPath $Bitstream -PathType Leaf)) {
    throw "Expected bitstream was not created: $Bitstream"
}
if ((Get-Item -LiteralPath $Bitstream).Length -le 0) {
    throw "Bitstream is empty: $Bitstream"
}

$ImplDirectory = Join-Path $BuildDirectory "impl"
$LogFiles = @(
    Get-ChildItem -LiteralPath $ImplDirectory -Recurse -File |
        Where-Object { $_.Extension -eq ".log" -or $_.Extension -eq ".txt" }
)
foreach ($LogFile in $LogFiles) {
    $LogText = [System.IO.File]::ReadAllText($LogFile.FullName)
    if ($LogText -match 'Cannot open file|(?i)\bERROR\s*[:(]|Unplaced[^0-9]*[1-9]') {
        throw "Gowin log contains an error or nonzero unplaced count: $($LogFile.FullName)"
    }
}

Write-BitNutStep "Checking official P&R reports"
& (Join-Path $PSScriptRoot "check-gowin-reports.ps1") `
    -BuildDirectory $BuildDirectory `
    -StrictTarget

$BitstreamSha = Get-BitNutSha256 $Bitstream
Write-Host "SHA-256: $BitstreamSha"
Write-Host "Built:    $Bitstream"
Write-Host "PASS: BIT NUT RUSH Windows FPGA build."
