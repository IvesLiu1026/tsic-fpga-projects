[CmdletBinding()]
param(
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "bit-nut-common.ps1")

Write-Host ""
Write-Host "BIT NUT RUSH Windows environment check" -ForegroundColor Cyan
Write-Host "PowerShell: $($PSVersionTable.PSVersion)"
Write-Host "Project:    $script:BitNutRoot"

if ($PSVersionTable.PSVersion.Major -lt 5) {
    throw "Windows PowerShell 5.1 or newer is required."
}

$RequiredFiles = @(
    ".vscode\tasks.json",
    ".vscode\run.ps1",
    ".vscode\build-bit-nut.ps1",
    ".vscode\program-bit-nut.ps1",
    ".vscode\flash.ps1",
    ".vscode\monitor.ps1",
    ".vscode\zip.ps1",
    "fpga\src\top.v",
    "fpga\src\bit_nut.cst",
    "fpga\src\bit_nut.sdc",
    "prebuilt\bit_nut.fs",
    "windows\original-baseline\SHA256SUMS"
)
foreach ($RelativeFile in $RequiredFiles) {
    $FullPath = Join-Path $script:BitNutRoot $RelativeFile
    if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
        throw "Required portable package file is missing: $RelativeFile"
    }
}

Assert-BitNutAssets
Write-Host "[OK] Three FPGA sprite ROMs and exact word counts."

$Prebuilt = Join-Path $script:BitNutRoot "prebuilt\bit_nut.fs"
$PrebuiltSha = Get-BitNutSha256 $Prebuilt
if ($PrebuiltSha -ne $script:BitNutProductionSha256) {
    throw "Prebuilt bitstream checksum mismatch. Found: $PrebuiltSha"
}
Write-Host "[OK] Prebuilt production bitstream: $PrebuiltSha"

$VerilogFiles = @(
    Get-ChildItem -LiteralPath @(
        (Join-Path $script:BitNutRoot "fpga\platform"),
        (Join-Path $script:BitNutRoot "fpga\src")
    ) -Recurse -File |
        Where-Object { $_.Extension -eq ".v" -or $_.Extension -eq ".vh" }
)
if ($VerilogFiles.Count -ne 21) {
    throw "Expected 21 self-contained Verilog .v/.vh files, found $($VerilogFiles.Count)."
}
Write-Host "[OK] Self-contained RTL source set: 21 files."

$TasksPath = Join-Path $script:BitNutRoot ".vscode\tasks.json"
$Tasks = Get-Content -LiteralPath $TasksPath -Raw -Encoding UTF8 |
    ConvertFrom-Json
$Labels = @($Tasks.tasks | ForEach-Object { [string]$_.label })
foreach ($RequiredLabel in @(
    "run",
    "check Windows environment",
    "build current T3-A",
    "run prebuilt (SRAM only)",
    "flash current T3-A (PERSISTENT - confirmation required)",
    "monitor",
    "zip"
)) {
    if ($Labels -notcontains $RequiredLabel) {
        throw "VS Code task is missing: $RequiredLabel"
    }
}
if (($Labels | Select-Object -Unique).Count -ne $Labels.Count) {
    throw "VS Code task labels are not unique."
}
foreach ($Task in $Tasks.tasks) {
    if ([string]$Task.command -ne "powershell.exe") {
        throw "VS Code task '$($Task.label)' does not use powershell.exe."
    }
    $TaskArguments = @($Task.args | ForEach-Object { [string]$_ })
    foreach ($RequiredArgument in @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File")) {
        if ($TaskArguments -notcontains $RequiredArgument) {
            throw "VS Code task '$($Task.label)' is missing argument $RequiredArgument."
        }
    }
    $FileArgumentIndex = [array]::IndexOf($TaskArguments, "-File")
    if ($FileArgumentIndex -lt 0 -or
        $FileArgumentIndex + 1 -ge $TaskArguments.Count) {
        throw "VS Code task '$($Task.label)' has no script after -File."
    }
    $TaskScript = $TaskArguments[$FileArgumentIndex + 1]
    $WorkspacePrefix = '${workspaceFolder}\'
    if (-not $TaskScript.StartsWith(
        $WorkspacePrefix,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "VS Code task '$($Task.label)' does not use a workspace-relative script."
    }
    $TaskRelativeScript = $TaskScript.Substring($WorkspacePrefix.Length)
    $TaskScriptPath = Join-Path $script:BitNutRoot $TaskRelativeScript
    if (-not (Test-Path -LiteralPath $TaskScriptPath -PathType Leaf)) {
        throw "VS Code task '$($Task.label)' points to a missing script: $TaskRelativeScript"
    }
}
$RunTask = @($Tasks.tasks | Where-Object { $_.label -eq "run" })
if ($RunTask.Count -ne 1 -or
    $RunTask[0].group.kind -ne "build" -or
    $RunTask[0].group.isDefault -ne $true) {
    throw "The 'run' task is not the default VS Code build task."
}
Write-Host "[OK] VS Code Run Task entries."

$WorkflowFiles = @(
    Get-ChildItem -LiteralPath (Join-Path $script:BitNutRoot ".vscode") -Filter "*.ps1" -File
)
$WorkflowFiles += @(
    Get-ChildItem -LiteralPath $script:BitNutRoot -Filter "*_WINDOWS.cmd" -File
)
$WorkflowFiles += Get-Item -LiteralPath $TasksPath
$WorkflowText = ($WorkflowFiles | ForEach-Object {
    [System.IO.File]::ReadAllText($_.FullName)
}) -join [Environment]::NewLine
$MacHomePrefix = ([string][char]47) + "Users" + ([string][char]47)
if ($WorkflowText.Contains($MacHomePrefix)) {
    throw "An active Windows workflow file contains a Mac absolute path."
}
if ($WorkflowText -match '(?i)--run\s+5') {
    throw "Unsafe Gowin run mode 5 appears in an active Windows workflow."
}
Write-Host "[OK] Active workflow contains no Mac project path or run mode 5."

$BaselineRoot = Join-Path $script:BitNutRoot "windows\original-baseline"
$BaselineManifest = Join-Path $BaselineRoot "SHA256SUMS"
foreach ($ManifestLine in [System.IO.File]::ReadAllLines($BaselineManifest)) {
    if ([string]::IsNullOrWhiteSpace($ManifestLine)) {
        continue
    }
    if ($ManifestLine -notmatch '^([0-9a-f]{64})  (.+)$') {
        throw "Invalid original-baseline checksum line: $ManifestLine"
    }
    $ExpectedSha = $Matches[1]
    $BaselineFile = Join-Path $BaselineRoot $Matches[2]
    if (-not (Test-Path -LiteralPath $BaselineFile -PathType Leaf)) {
        throw "Archived original file is missing: $($Matches[2])"
    }
    if ((Get-BitNutSha256 $BaselineFile) -ne $ExpectedSha) {
        throw "Archived original file changed: $($Matches[2])"
    }
}
Write-Host "[OK] Original Windows baseline snapshot checksums."

if ($DryRun) {
    Write-Host "[DRY RUN] Gowin executable discovery skipped." -ForegroundColor Yellow
}
else {
    $GwSh = Resolve-BitNutGowinTool "gw_sh.exe" $GowinHome
    $Programmer = Resolve-BitNutGowinTool "programmer_cli.exe" $GowinHome

    $IdeDirectory = Split-Path -Parent (Split-Path -Parent $GwSh)
    $ResolvedGowinHome = Split-Path -Parent $IdeDirectory
    $DeviceCsv = Join-Path $IdeDirectory "data\device\device_info.csv"
    $DeviceData = Join-Path $IdeDirectory (
        "share\device\$script:BitNutDevice\$script:BitNutDevice.dat"
    )
    if (-not (Test-Path -LiteralPath $DeviceCsv -PathType Leaf)) {
        throw "Selected Gowin installation has no device database: $DeviceCsv"
    }
    $DeviceCsvText = [System.IO.File]::ReadAllText($DeviceCsv)
    if (-not $DeviceCsvText.Contains($script:BitNutPart)) {
        throw "Selected Gowin installation does not support part $script:BitNutPart. Set GOWIN_HOME to a complete Gowin Education installation."
    }
    if (-not (Test-Path -LiteralPath $DeviceData -PathType Leaf)) {
        throw "Selected Gowin installation is missing device data: $DeviceData"
    }

    $ExpectedProgrammer = Join-Path $ResolvedGowinHome (
        "Programmer\bin\programmer_cli.exe"
    )
    if ((Test-Path -LiteralPath $ExpectedProgrammer -PathType Leaf) -and
        [System.IO.Path]::GetFullPath($Programmer) -ne
        [System.IO.Path]::GetFullPath($ExpectedProgrammer)) {
        throw "Gowin IDE and Programmer came from different installations. Set GOWIN_HOME to one complete installation."
    }

    Write-Host "[OK] Gowin shell: $GwSh"
    Write-Host "[OK] Programmer:  $Programmer"
    Write-Host "[OK] Device database contains $script:BitNutPart (version $script:BitNutDeviceVersion)."
}

Write-Host ""
Write-Host "PASS: Windows project environment is ready." -ForegroundColor Green
