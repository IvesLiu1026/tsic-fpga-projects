Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

$script:DinoRoot = [System.IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot "..")
)
$script:DinoDevice = "GW1NSR-4C"
$script:DinoPart = "GW1NSR-LV4CQN48PC6/I5"
$script:DinoDeviceVersion = "NA"
$script:DinoProject = Join-Path $script:DinoRoot "dino_game.gprj"
$script:DinoBuildDirectory = Join-Path $script:DinoRoot "build\windows\dino_game-stage"
$script:DinoStagedProject = Join-Path $script:DinoBuildDirectory "dino_game.gprj"
$script:DinoBitstream = Join-Path $script:DinoBuildDirectory "impl\pnr\dino_game.fs"

function Write-DinoStep {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function ConvertTo-DinoForwardPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    return ([System.IO.Path]::GetFullPath($Path) -replace "\\", "/")
}

function ConvertTo-DinoTclPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $Value = ConvertTo-DinoForwardPath $Path
    $Value = $Value.Replace('$', '\$')
    $Value = $Value.Replace('[', '\[')
    $Value = $Value.Replace(']', '\]')
    $Value = $Value.Replace('"', '\"')
    return $Value
}

function Get-DinoGowinCandidates {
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
            Sort-Object FullName |
            ForEach-Object { $Candidates.Add($_.FullName) }
    }

    return @($Candidates | Select-Object -Unique)
}

function Resolve-DinoGowinTool {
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

    foreach ($CandidateHome in (Get-DinoGowinCandidates $GowinHome)) {
        $CandidateTool = Join-Path $CandidateHome $RelativeTool
        if (Test-Path -LiteralPath $CandidateTool -PathType Leaf) {
            return [System.IO.Path]::GetFullPath($CandidateTool)
        }
    }

    $FromPath = Get-Command $Tool -ErrorAction SilentlyContinue
    if ($null -ne $FromPath -and
        -not [string]::IsNullOrWhiteSpace([string]$FromPath.Source)) {
        return [System.IO.Path]::GetFullPath([string]$FromPath.Source)
    }

    throw "$Tool was not found. Install Gowin Education, or set GOWIN_HOME to its installation folder."
}

function Get-DinoSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Write-DinoUtf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $Encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $Encoding)
}

function Get-DinoProjectXml {
    $ProjectText = [System.IO.File]::ReadAllText($script:DinoProject)
    # Gowin writes version="1", which its own loader accepts but strict .NET XML
    # rejects. Normalize only the in-memory declaration; never edit the project.
    $ProjectText = $ProjectText -replace '^<\?xml version="1"', '<?xml version="1.0"'
    return [xml]$ProjectText
}

function Assert-DinoBuildDirectory {
    param([Parameter(Mandatory = $true)][string]$BuildDirectory)
    $Expected = [System.IO.Path]::GetFullPath($script:DinoBuildDirectory)
    $Resolved = [System.IO.Path]::GetFullPath($BuildDirectory)
    if (-not $Resolved.Equals(
        $Expected,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Refusing unexpected build directory: $Resolved"
    }
}

function Assert-DinoAssets {
    $KnownAssets = [ordered]@{
        "src\assets\dino_skin_4bpp.mem" = [pscustomobject]@{ Words = 4096; Width = 1 }
        "src\assets\dino_object_4bpp.mem" = [pscustomobject]@{ Words = 2048; Width = 1 }
        "src\assets\dino_message_1bpp.mem" = [pscustomobject]@{ Words = 32768; Width = 1 }
    }

    foreach ($RelativePath in $KnownAssets.Keys) {
        $FullPath = Join-Path $script:DinoRoot $RelativePath
        if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
            throw "Required FPGA asset is missing: $FullPath"
        }

        $Lines = [System.IO.File]::ReadAllLines($FullPath)
        $Spec = $KnownAssets[$RelativePath]
        if ($Lines.Count -ne $Spec.Words) {
            throw "Wrong word count in $RelativePath. Expected $($Spec.Words), found $($Lines.Count)."
        }
        $WordPattern = '^[0-9A-Fa-f]{' + $Spec.Width + '}$'
        foreach ($Line in $Lines) {
            if ($Line -notmatch $WordPattern) {
                throw "Invalid ROM word in ${RelativePath}: $Line"
            }
        }
    }

    $AssetDirectory = Join-Path $script:DinoRoot "src\assets"
    foreach ($Asset in (Get-ChildItem -LiteralPath $AssetDirectory -Filter "*.mem" -File)) {
        $RelativeAsset = $Asset.FullName.Substring($script:DinoRoot.Length + 1) -replace '/', '\'
        if ($KnownAssets.Contains($RelativeAsset)) {
            continue
        }
        $Lines = [System.IO.File]::ReadAllLines($Asset.FullName)
        if ($Lines.Count -eq 0) {
            throw "FPGA asset is empty: $($Asset.FullName)"
        }
        foreach ($Line in $Lines) {
            if ($Line -notmatch '^[0-9A-Fa-f]+$') {
                throw "Invalid hexadecimal ROM word in $($Asset.FullName): $Line"
            }
        }
    }
}

function Assert-DinoProject {
    if (-not (Test-Path -LiteralPath $script:DinoProject -PathType Leaf)) {
        throw "The fixed Gowin project is missing: $script:DinoProject"
    }
    if ([System.IO.Path]::GetFileName($script:DinoProject) -cne "dino_game.gprj") {
        throw "The active Gowin project must be named dino_game.gprj."
    }

    $ProjectXml = Get-DinoProjectXml
    $DeviceNode = $ProjectXml.Project.Device
    if ([string]$DeviceNode.name -cne $script:DinoDevice -or
        [string]$DeviceNode.pn -cne $script:DinoPart) {
        throw "dino_game.gprj does not target $script:DinoPart."
    }

    $EnabledPaths = New-Object System.Collections.Generic.List[string]
    foreach ($FileNode in $ProjectXml.Project.FileList.File) {
        if ([string]$FileNode.enable -ne "1") {
            continue
        }
        $RelativePath = ([string]$FileNode.path) -replace '/', '\'
        if ([string]::IsNullOrWhiteSpace($RelativePath) -or
            [System.IO.Path]::IsPathRooted($RelativePath) -or
            $RelativePath -match '(^|\\)\.\.(\\|$)') {
            throw "Unsafe project input path in dino_game.gprj: $RelativePath"
        }
        $FullPath = Join-Path $script:DinoRoot $RelativePath
        if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
            throw "Project input is missing: $RelativePath"
        }
        $EnabledPaths.Add($RelativePath)
    }

    foreach ($RequiredPath in @(
        "src\top.v",
        "src\hdmi_coin.cst",
        "src\hdmi_coin.sdc"
    )) {
        if ($EnabledPaths -notcontains $RequiredPath) {
            throw "dino_game.gprj is missing required input: $RequiredPath"
        }
    }
    if ($EnabledPaths.Count -eq 0) {
        throw "dino_game.gprj has no enabled build inputs."
    }

    $CurrentBuildInputs = @(
        Get-ChildItem -LiteralPath (Join-Path $script:DinoRoot "src") -Recurse -File |
            Where-Object {
                $_.Extension -eq ".v" -or
                $_.Extension -eq ".vh" -or
                $_.Extension -eq ".cst" -or
                $_.Extension -eq ".sdc"
            } |
            ForEach-Object {
                $_.FullName.Substring($script:DinoRoot.Length + 1) -replace '/', '\'
            }
    )
    foreach ($CurrentInput in $CurrentBuildInputs) {
        if ($EnabledPaths -notcontains $CurrentInput) {
            throw "Current source is not listed in the fixed dino_game.gprj: $CurrentInput"
        }
    }
}

function Assert-DinoBuildBinding {
    $BitstreamHashPath = "$script:DinoBitstream.sha256"
    $SourceManifestPath = Join-Path $script:DinoBuildDirectory "CURRENT_SOURCE_SHA256SUMS"
    $BindingPath = Join-Path $script:DinoBuildDirectory "BUILD_BINDING_SHA256"
    foreach ($EvidencePath in @(
        $script:DinoBitstream,
        $BitstreamHashPath,
        $SourceManifestPath,
        $BindingPath
    )) {
        if (-not (Test-Path -LiteralPath $EvidencePath -PathType Leaf)) {
            throw "Build-binding evidence is missing; rebuild current source: $EvidencePath"
        }
    }

    $BitstreamSha = Get-DinoSha256 $script:DinoBitstream
    $ExpectedHashLine = $BitstreamSha + "  dino_game.fs"
    $HashLines = @([System.IO.File]::ReadAllLines($BitstreamHashPath))
    if ($HashLines.Count -ne 1 -or $HashLines[0] -cne $ExpectedHashLine) {
        throw "Bitstream checksum evidence does not match the fixed dino_game.fs."
    }

    $SourceManifestSha = Get-DinoSha256 $SourceManifestPath
    $RootProjectSha = Get-DinoSha256 $script:DinoProject
    $BindingLines = @([System.IO.File]::ReadAllLines($BindingPath))
    foreach ($ExpectedBindingLine in @(
        ($RootProjectSha + "  root-dino_game.gprj"),
        ($SourceManifestSha + "  CURRENT_SOURCE_SHA256SUMS"),
        ($BitstreamSha + "  impl/pnr/dino_game.fs")
    )) {
        if ($BindingLines -cnotcontains $ExpectedBindingLine) {
            throw "Build binding does not match current source and fixed bitstream: $ExpectedBindingLine"
        }
    }

    foreach ($ManifestLine in [System.IO.File]::ReadAllLines($SourceManifestPath)) {
        if ($ManifestLine -notmatch '^([0-9a-f]{64})  (.+)$') {
            throw "Invalid current-source checksum line: $ManifestLine"
        }
        $ExpectedInputSha = $Matches[1]
        $RelativeInput = $Matches[2]
        $CurrentInput = Join-Path $script:DinoRoot ($RelativeInput -replace '/', '\')
        if (-not (Test-Path -LiteralPath $CurrentInput -PathType Leaf) -or
            (Get-DinoSha256 $CurrentInput) -ne $ExpectedInputSha) {
            throw "Current root source no longer matches the built bitstream: $RelativeInput"
        }
    }

    return $BitstreamSha
}
