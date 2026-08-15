Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

$script:BitNutRoot = [System.IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot "..")
)
$script:BitNutDevice = "GW1NSR-4C"
$script:BitNutPart = "GW1NSR-LV4CQN48PC6/I5"
$script:BitNutDeviceVersion = "NA"
$script:BitNutProductionSha256 = "feb0558b19df354480cae216b5d6cf4a1b7a79d832e1722e0df92803329aca80"

function Write-BitNutStep {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function ConvertTo-BitNutForwardPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    return ([System.IO.Path]::GetFullPath($Path) -replace "\\", "/")
}

function ConvertTo-BitNutTclPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $Value = ConvertTo-BitNutForwardPath $Path
    $Value = $Value.Replace('$', '\$')
    $Value = $Value.Replace('[', '\[')
    $Value = $Value.Replace(']', '\]')
    $Value = $Value.Replace('"', '\"')
    return $Value
}

function Get-BitNutGowinCandidates {
    param([string]$GowinHome)

    $Candidates = New-Object System.Collections.Generic.List[string]
    if (-not [string]::IsNullOrWhiteSpace($GowinHome)) {
        $Candidates.Add($GowinHome)
    }
    if (-not [string]::IsNullOrWhiteSpace($env:GOWIN_HOME)) {
        $Candidates.Add($env:GOWIN_HOME)
    }
    $Candidates.Add("C:\Gowin\Gowin_V1.9.11.03_Education_x64")

    if (Test-Path -LiteralPath "C:\Gowin" -PathType Container) {
        Get-ChildItem -LiteralPath "C:\Gowin" -Directory |
            Where-Object { $_.Name -like "Gowin*" } |
            Sort-Object LastWriteTime -Descending |
            ForEach-Object { $Candidates.Add($_.FullName) }
    }

    return @($Candidates | Select-Object -Unique)
}

function Resolve-BitNutGowinTool {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet("gw_sh.exe", "programmer_cli.exe")]
        [string]$Tool,
        [string]$GowinHome
    )

    if ($Tool -eq "gw_sh.exe") {
        $RelativeTool = "IDE\bin\gw_sh.exe"
    }
    else {
        $RelativeTool = "Programmer\bin\programmer_cli.exe"
    }

    foreach ($CandidateHome in (Get-BitNutGowinCandidates $GowinHome)) {
        $CandidateTool = Join-Path $CandidateHome $RelativeTool
        if (Test-Path -LiteralPath $CandidateTool -PathType Leaf) {
            return [System.IO.Path]::GetFullPath($CandidateTool)
        }
    }

    $FromPath = Get-Command $Tool -ErrorAction SilentlyContinue
    if ($null -ne $FromPath) {
        if (-not [string]::IsNullOrWhiteSpace([string]$FromPath.Source)) {
            return [System.IO.Path]::GetFullPath([string]$FromPath.Source)
        }
    }

    throw "$Tool was not found. Install Gowin Education, or set GOWIN_HOME to its installation folder."
}

function Get-BitNutSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Assert-BitNutAssets {
    $ExpectedAssets = [ordered]@{
        "fpga\src\assets\bit_nut_squirrel_8x32_4bpp.mem" = 8192
        "fpga\src\assets\bit_nut_items_16x16_4bpp.mem" = 4096
        "fpga\src\assets\bit_nut_obstacles_4x32_4bpp.mem" = 4096
    }

    foreach ($RelativePath in $ExpectedAssets.Keys) {
        $FullPath = Join-Path $script:BitNutRoot $RelativePath
        if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
            throw "Required FPGA asset is missing: $FullPath"
        }

        $Lines = [System.IO.File]::ReadAllLines($FullPath)
        if ($Lines.Count -ne $ExpectedAssets[$RelativePath]) {
            throw "Wrong word count in $RelativePath. Expected $($ExpectedAssets[$RelativePath]), found $($Lines.Count)."
        }
        foreach ($Line in $Lines) {
            if ($Line -notmatch '^[0-9A-Fa-f]$') {
                throw "Invalid 4-bpp word in ${RelativePath}: $Line"
            }
        }
    }
}

function Write-BitNutUtf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $Encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $Encoding)
}

function Assert-BitNutBuildDirectory {
    param([Parameter(Mandatory = $true)][string]$BuildDirectory)
    $BuildRoot = [System.IO.Path]::GetFullPath(
        (Join-Path $script:BitNutRoot "build")
    )
    $ResolvedBuild = [System.IO.Path]::GetFullPath($BuildDirectory)
    $Prefix = $BuildRoot.TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    ) + [System.IO.Path]::DirectorySeparatorChar

    if (-not $ResolvedBuild.StartsWith(
        $Prefix,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Refusing unexpected build directory: $ResolvedBuild"
    }
}
