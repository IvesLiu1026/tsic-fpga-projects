[CmdletBinding()]
param(
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "dino-windows-common.ps1")

Write-DinoStep "Checking the fixed T4-B Dino project and FPGA assets"
& (Join-Path $PSScriptRoot "check-dino-assets.ps1")
Assert-DinoProject
Assert-DinoAssets
Assert-DinoBuildDirectory $script:DinoBuildDirectory

if (Test-Path -LiteralPath $script:DinoBuildDirectory) {
    Remove-Item -LiteralPath $script:DinoBuildDirectory -Recurse -Force
}
New-Item -ItemType Directory -Path $script:DinoBuildDirectory -Force | Out-Null

Copy-Item -LiteralPath $script:DinoProject -Destination $script:DinoStagedProject
Copy-Item -LiteralPath (Join-Path $script:DinoRoot "src") `
    -Destination $script:DinoBuildDirectory `
    -Recurse

$RootProjectXml = Get-DinoProjectXml
$RootInputPaths = New-Object System.Collections.Generic.List[string]
$RootInputPaths.Add("dino_game.gprj")
foreach ($FileNode in $RootProjectXml.Project.FileList.File) {
    if ([string]$FileNode.enable -eq "1") {
        $NormalizedProjectPath = ([string]$FileNode.path) -replace '\\', '/'
        $RootInputPaths.Add($NormalizedProjectPath)
    }
}
foreach ($Asset in (Get-ChildItem -LiteralPath (Join-Path $script:DinoRoot "src\assets") -Filter "*.mem" -File |
    Sort-Object FullName)) {
    $RelativeAsset = $Asset.FullName.Substring($script:DinoRoot.Length + 1) -replace '\\', '/'
    if (-not $RootInputPaths.Contains($RelativeAsset)) {
        $RootInputPaths.Add($RelativeAsset)
    }
}
$SourceManifestLines = New-Object System.Collections.Generic.List[string]
$RootInputHashes = @{}
foreach ($RelativeInput in ($RootInputPaths | Select-Object -Unique | Sort-Object)) {
    $InputPath = Join-Path $script:DinoRoot ($RelativeInput -replace '/', '\')
    if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
        throw "Current source manifest input is missing: $RelativeInput"
    }
    $InputSha = Get-DinoSha256 $InputPath
    $RootInputHashes[$RelativeInput] = $InputSha
    $SourceManifestLines.Add($InputSha + "  " + $RelativeInput)
}
$SourceManifestPath = Join-Path $script:DinoBuildDirectory "CURRENT_SOURCE_SHA256SUMS"
Write-DinoUtf8NoBom $SourceManifestPath (
    ($SourceManifestLines.ToArray() -join [Environment]::NewLine) +
    [Environment]::NewLine
)
$SourceManifestSha = Get-DinoSha256 $SourceManifestPath
$RootProjectSha = Get-DinoSha256 $script:DinoProject
$StagedProjectSha = Get-DinoSha256 $script:DinoStagedProject
if ($StagedProjectSha -ne $RootProjectSha) {
    throw "The staged dino_game.gprj is not byte-identical to the current root project."
}
foreach ($RelativeInput in $RootInputHashes.Keys) {
    $StagedInput = Join-Path $script:DinoBuildDirectory ($RelativeInput -replace '/', '\')
    if (-not (Test-Path -LiteralPath $StagedInput -PathType Leaf) -or
        (Get-DinoSha256 $StagedInput) -ne $RootInputHashes[$RelativeInput]) {
        throw "Staged input is not byte-identical to current root source: $RelativeInput"
    }
}

Write-DinoStep "Staging absolute ROM initialization paths"
$StagedSourceRoot = Join-Path $script:DinoBuildDirectory "src"
$AssetPattern = '(?<![A-Za-z0-9_./-])src/assets/[A-Za-z0-9_.-]+\.mem'
$ReferencedAssets = New-Object System.Collections.Generic.List[string]
$SourceFiles = @(
    Get-ChildItem -LiteralPath $StagedSourceRoot -Recurse -File |
        Where-Object { $_.Extension -eq ".v" -or $_.Extension -eq ".vh" } |
        Sort-Object FullName
)
if ($SourceFiles.Count -eq 0) {
    throw "No staged Verilog source files were found."
}

foreach ($SourceFile in $SourceFiles) {
    $Content = [System.IO.File]::ReadAllText($SourceFile.FullName)
    $Matches = @([regex]::Matches($Content, $AssetPattern))
    $RelativeAssetsInFile = @(
        $Matches | ForEach-Object { [string]$_.Value } | Select-Object -Unique
    )
    foreach ($RelativeAsset in $RelativeAssetsInFile) {
        $SourceAsset = Join-Path $script:DinoRoot ($RelativeAsset -replace '/', '\')
        if (-not (Test-Path -LiteralPath $SourceAsset -PathType Leaf)) {
            throw "RTL references a missing ROM asset: $RelativeAsset"
        }
        $AbsoluteAsset = ConvertTo-DinoForwardPath $SourceAsset
        if ($AbsoluteAsset.Contains('"')) {
            throw "ROM asset path contains an unsupported quote: $AbsoluteAsset"
        }
        $Content = $Content.Replace($RelativeAsset, $AbsoluteAsset)
        if (-not $ReferencedAssets.Contains($RelativeAsset)) {
            $ReferencedAssets.Add($RelativeAsset)
        }
    }
    Write-DinoUtf8NoBom $SourceFile.FullName $Content
}

if ($ReferencedAssets.Count -eq 0) {
    throw "No src/assets/*.mem references were found in the staged RTL."
}
foreach ($SourceFile in $SourceFiles) {
    $Content = [System.IO.File]::ReadAllText($SourceFile.FullName)
    if ([regex]::IsMatch($Content, $AssetPattern)) {
        throw "Relative ROM path remains after staging: $($SourceFile.FullName)"
    }
    foreach ($QuotedMem in [regex]::Matches($Content, '"([^"\r\n]+\.mem)"')) {
        $MemPath = [string]$QuotedMem.Groups[1].Value
        if ($MemPath -notmatch '^/' -and $MemPath -notmatch '^[A-Za-z]:/') {
            throw "Unsupported relative ROM path remains after staging: $MemPath in $($SourceFile.FullName)"
        }
    }
}

$TclProject = ConvertTo-DinoTclPath $script:DinoStagedProject
$TclContent = @(
    "open_project `"$TclProject`"",
    "run all",
    "run close"
) -join [Environment]::NewLine
$TclContent += [Environment]::NewLine
$TclPath = Join-Path $script:DinoBuildDirectory "build-dino.tcl"
Write-DinoUtf8NoBom $TclPath $TclContent

Write-Host "Project:       $script:DinoProject"
Write-Host "Staged project: $script:DinoStagedProject"
Write-Host "Target part:   $script:DinoPart"
Write-Host "Verilog files: $($SourceFiles.Count)"
Write-Host "ROM files:     $($ReferencedAssets.Count)"
Write-Host "Build folder:  $script:DinoBuildDirectory"
Write-Host "Fixed output:  $script:DinoBitstream"
Write-Host "Root project SHA-256:   $RootProjectSha"
Write-Host "Source manifest SHA-256: $SourceManifestSha"
Write-Host "Source manifest:         $SourceManifestPath"

if ($DryRun) {
    Write-Host "DRY RUN: Gowin was not started." -ForegroundColor Yellow
    Write-Host "PASS: disposable dino_game.gprj build plan generated."
    return
}

$GwSh = Resolve-DinoGowinTool "gw_sh.exe" $GowinHome
Write-DinoStep "Building the current T4-B Dino source with Gowin"
Write-Host "Gowin shell: $GwSh"

$GowinOutput = New-Object System.Collections.Generic.List[string]
Push-Location $script:DinoBuildDirectory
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
    $GowinText -match '(?i)\bERROR\s*[:(]|\bFailed\b|\bFatal\b|Cannot open file|Can not open file|memory initialization.*(?:fail|error)') {
    throw "Gowin build failed with exit code $GowinExitCode."
}

if (-not (Test-Path -LiteralPath $script:DinoBitstream -PathType Leaf)) {
    throw "The fixed bitstream was not created: $script:DinoBitstream"
}
if ((Get-Item -LiteralPath $script:DinoBitstream).Length -le 0) {
    throw "Bitstream is empty: $script:DinoBitstream"
}

$ImplDirectory = Join-Path $script:DinoBuildDirectory "impl"
foreach ($LogFile in (Get-ChildItem -LiteralPath $ImplDirectory -Recurse -File |
    Where-Object { $_.Extension -eq ".log" -or $_.Extension -eq ".txt" })) {
    $LogText = [System.IO.File]::ReadAllText($LogFile.FullName)
    if ($LogText -match '(?i)Cannot open file|Can not open file|Failed to open.*\.mem|memory initialization.*(?:fail|error)|\bERROR\s*[:(]|\bFatal\b|Unplaced[^0-9]*[1-9]') {
        throw "Gowin log contains an asset, implementation, or placement error: $($LogFile.FullName)"
    }
}

Write-DinoStep "Checking fixed official P&R reports"
& (Join-Path $PSScriptRoot "check-gowin-reports.ps1") `
    -BuildDirectory $script:DinoBuildDirectory `
    -StrictTarget

Write-DinoStep "Confirming root source did not change during the build"
Assert-DinoProject
Assert-DinoAssets
foreach ($ManifestLine in $SourceManifestLines) {
    if ($ManifestLine -notmatch '^([0-9a-f]{64})  (.+)$') {
        throw "Invalid generated source manifest line: $ManifestLine"
    }
    $ExpectedInputSha = $Matches[1]
    $RelativeInput = $Matches[2]
    $CurrentInput = Join-Path $script:DinoRoot ($RelativeInput -replace '/', '\')
    if (-not (Test-Path -LiteralPath $CurrentInput -PathType Leaf) -or
        (Get-DinoSha256 $CurrentInput) -ne $ExpectedInputSha) {
        throw "Root source changed while Gowin was building: $RelativeInput"
    }
}

$BitstreamSha = Get-DinoSha256 $script:DinoBitstream
$HashPath = "$script:DinoBitstream.sha256"
Write-DinoUtf8NoBom $HashPath (
    $BitstreamSha + "  dino_game.fs" + [Environment]::NewLine
)
$BindingPath = Join-Path $script:DinoBuildDirectory "BUILD_BINDING_SHA256"
Write-DinoUtf8NoBom $BindingPath (
    $RootProjectSha + "  root-dino_game.gprj" + [Environment]::NewLine +
    $SourceManifestSha + "  CURRENT_SOURCE_SHA256SUMS" + [Environment]::NewLine +
    $BitstreamSha + "  impl/pnr/dino_game.fs" + [Environment]::NewLine
)
Write-Host "SHA-256: $BitstreamSha"
Write-Host "Hash file: $HashPath"
Write-Host "Build binding: $BindingPath"
Write-Host "Built:     $script:DinoBitstream"
Write-Host "PASS: T4-B Dino Windows FPGA build." -ForegroundColor Green
