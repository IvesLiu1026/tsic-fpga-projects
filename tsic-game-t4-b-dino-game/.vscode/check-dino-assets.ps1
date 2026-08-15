[CmdletBinding()]
param([string]$PythonExecutable)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$Converter = Join-Path $Root "tools\build_dino_assets.py"
if (-not (Test-Path -LiteralPath $Converter -PathType Leaf)) {
    throw "Dino asset checker is missing: $Converter"
}

$PythonCandidates = New-Object System.Collections.Generic.List[string]
if (-not [string]::IsNullOrWhiteSpace($PythonExecutable)) {
    $PythonCandidates.Add($PythonExecutable)
}
foreach ($Candidate in @("python.exe", "py.exe", "python3.exe", "python3", "python")) {
    $PythonCandidates.Add($Candidate)
}

$ResolvedPython = $null
foreach ($Candidate in ($PythonCandidates | Select-Object -Unique)) {
    if (Test-Path -LiteralPath $Candidate -PathType Leaf) {
        $ResolvedPython = [System.IO.Path]::GetFullPath($Candidate)
        break
    }
    $Command = Get-Command $Candidate -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -ne $Command -and
        -not [string]::IsNullOrWhiteSpace([string]$Command.Source)) {
        $ResolvedPython = [System.IO.Path]::GetFullPath([string]$Command.Source)
        break
    }
}
if ([string]::IsNullOrWhiteSpace($ResolvedPython)) {
    throw "Python 3 was not found. Install Python 3 or pass -PythonExecutable with its full path."
}

$ProtectedOutputs = @(
    "src\assets\dino_skin_4bpp.mem",
    "src\assets\dino_object_4bpp.mem",
    "src\assets\dino_message_1bpp.mem",
    "art\generated\dino_skin_4bpp_atlas.png",
    "art\generated\dino_skin_4bpp_preview.png",
    "art\generated\dino_object_4bpp_atlas.png",
    "art\generated\dino_object_4bpp_preview.png",
    "art\generated\dino_message_1bpp_atlas.png",
    "art\generated\dino_message_1bpp_preview.png",
    "art\generated\dino_message_1bpp_metadata.json",
    "art\generated\dino_assets_metadata.json"
)
$BeforeHashes = @{}
foreach ($RelativeOutput in $ProtectedOutputs) {
    $OutputPath = Join-Path $Root $RelativeOutput
    if (Test-Path -LiteralPath $OutputPath -PathType Leaf) {
        $BeforeHashes[$RelativeOutput] =
            (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    else {
        $BeforeHashes[$RelativeOutput] = "missing"
    }
}

$PythonArguments = New-Object System.Collections.Generic.List[string]
if ([System.IO.Path]::GetFileName($ResolvedPython) -ieq "py.exe") {
    $PythonArguments.Add("-3")
}
$PythonArguments.Add($Converter)
$PythonArguments.Add("--check")

Write-Host "Checking GPT Image 2 Dino assets without writing outputs..."
Write-Host "Python: $ResolvedPython"
& $ResolvedPython @PythonArguments
$PythonExitCode = $LASTEXITCODE
if ($PythonExitCode -ne 0) {
    throw "Dino asset freshness check failed with exit code $PythonExitCode."
}

foreach ($RelativeOutput in $ProtectedOutputs) {
    $OutputPath = Join-Path $Root $RelativeOutput
    $AfterHash = "missing"
    if (Test-Path -LiteralPath $OutputPath -PathType Leaf) {
        $AfterHash =
            (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    if ($AfterHash -cne $BeforeHashes[$RelativeOutput]) {
        throw "Read-only Dino asset check unexpectedly changed: $RelativeOutput"
    }
}

Write-Host "PASS: Dino asset check was read-only." -ForegroundColor Green
