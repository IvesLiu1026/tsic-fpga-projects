[CmdletBinding()]
param(
    [string]$GowinHome = $env:GOWIN_HOME,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "dino-windows-common.ps1")

Write-Host ""
Write-Host "T4-B DINO GAME Windows environment check" -ForegroundColor Cyan
Write-Host "PowerShell: $($PSVersionTable.PSVersion)"
Write-Host "Project:    $script:DinoRoot"

if ($PSVersionTable.PSVersion.Major -lt 5) {
    throw "Windows PowerShell 5.1 or newer is required."
}

$RequiredFiles = @(
    ".vscode\tasks.json",
    ".vscode\dino-windows-common.ps1",
    ".vscode\build-dino.ps1",
    ".vscode\check-dino-assets.ps1",
    ".vscode\check-gowin-reports.ps1",
    ".vscode\check-windows.ps1",
    ".vscode\program-dino.ps1",
    ".vscode\run.ps1",
    ".vscode\flash.ps1",
    ".vscode\monitor.ps1",
    ".vscode\zip.ps1",
    "CHECK_WINDOWS.cmd",
    "RUN_WINDOWS.cmd",
    "FLASH_WINDOWS.cmd",
    "dino_game.gprj",
    "src\top.v",
    "src\hdmi_coin.cst",
    "src\hdmi_coin.sdc",
    "tools\build_dino_assets.py",
    "windows\original-baseline\README.md",
    "windows\original-baseline\SHA256SUMS"
)
foreach ($RelativeFile in $RequiredFiles) {
    $FullPath = Join-Path $script:DinoRoot $RelativeFile
    if (-not (Test-Path -LiteralPath $FullPath -PathType Leaf)) {
        throw "Required portable package file is missing: $RelativeFile"
    }
}

Assert-DinoProject
Assert-DinoAssets
& (Join-Path $PSScriptRoot "check-dino-assets.ps1")
Write-Host "[OK] Fixed dino_game.gprj and fresh, self-contained Dino ROM assets."

$TasksPath = Join-Path $script:DinoRoot ".vscode\tasks.json"
$Tasks = Get-Content -LiteralPath $TasksPath -Raw -Encoding UTF8 |
    ConvertFrom-Json
$Labels = @($Tasks.tasks | ForEach-Object { [string]$_.label })
foreach ($RequiredLabel in @(
    "run",
    "check Windows environment",
    "build current T4-B Dino",
    "flash current T4-B Dino (PERSISTENT - confirmation required)",
    "check Dino assets (read-only)",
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
foreach ($RemovedLabel in @("png2mem", "bitmap2mem")) {
    if ($Labels -contains $RemovedLabel) {
        throw "Unsafe legacy Coin asset task is still active: $RemovedLabel"
    }
}
foreach ($RemovedScript in @(
    ".vscode\png2mem.ps1",
    ".vscode\bitmap2mem.ps1"
)) {
    if (Test-Path -LiteralPath (Join-Path $script:DinoRoot $RemovedScript)) {
        throw "Unsafe legacy Coin asset converter is still active: $RemovedScript"
    }
}
if (($Labels -join [Environment]::NewLine) -match '(?i)prebuilt') {
    throw "The active workflow must not expose a prebuilt programming task."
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
    $TaskScriptPath = Join-Path $script:DinoRoot $TaskRelativeScript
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
Write-Host "[OK] VS Code tasks build current source; no prebuilt task exists."

$WorkflowFiles = @(
    Get-ChildItem -LiteralPath (Join-Path $script:DinoRoot ".vscode") -Filter "*.ps1" -File
)
$WorkflowFiles += @(
    Get-ChildItem -LiteralPath $script:DinoRoot -Filter "*_WINDOWS.cmd" -File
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
$ProgramScript = [System.IO.File]::ReadAllText(
    (Join-Path $script:DinoRoot ".vscode\program-dino.ps1")
)
foreach ($RequiredProgramText in @(
    '$RunMode = "2"',
    '$RunMode = "6"',
    'FLASH T4-B DINO',
    '100%',
    'Verify Success',
    'Finished.'
)) {
    if (-not $ProgramScript.Contains($RequiredProgramText)) {
        throw "Programming safety check is missing: $RequiredProgramText"
    }
}
$CommonScript = [System.IO.File]::ReadAllText(
    (Join-Path $script:DinoRoot ".vscode\dino-windows-common.ps1")
)
foreach ($FixedPathText in @(
    'dino_game.gprj',
    'build\windows\dino_game-stage',
    'impl\pnr\dino_game.fs'
)) {
    if (-not $CommonScript.Contains($FixedPathText)) {
        throw "Fixed project/output path check is missing: $FixedPathText"
    }
}
$BuildScript = [System.IO.File]::ReadAllText(
    (Join-Path $script:DinoRoot ".vscode\build-dino.ps1")
)
foreach ($ForbiddenBuildPattern in @(
    'Sort-Object\s+LastWriteTime',
    'Get-ChildItem[^\r\n]*(?:\*\.fs|Filter\s+["'']\*\.fs)',
    'hdmi_coin\.(?:prj|gprj)',
    '\*\.(?:prj|gprj)'
)) {
    if ($BuildScript -match $ForbiddenBuildPattern) {
        throw "The active build script contains dynamic or legacy project/bitstream selection."
    }
}
Write-Host "[OK] SRAM is run 2; Flash is run 6 with exact confirmation and output gates."

$BaselineRoot = Join-Path $script:DinoRoot "windows\original-baseline"
$BaselineManifest = Join-Path $BaselineRoot "SHA256SUMS"
$ManifestPaths = @{}
foreach ($ManifestLine in [System.IO.File]::ReadAllLines($BaselineManifest)) {
    if ([string]::IsNullOrWhiteSpace($ManifestLine)) {
        continue
    }
    if ($ManifestLine -notmatch '^([0-9a-f]{64})  (.+)$') {
        throw "Invalid original-baseline checksum line: $ManifestLine"
    }
    $ExpectedSha = $Matches[1]
    $RelativeBaselineFile = $Matches[2] -replace '\\', '/'
    if ($ManifestPaths.ContainsKey($RelativeBaselineFile)) {
        throw "Duplicate original-baseline checksum path: $RelativeBaselineFile"
    }
    $ManifestPaths[$RelativeBaselineFile] = $true
    $BaselineFile = Join-Path $BaselineRoot ($RelativeBaselineFile -replace '/', '\')
    if (-not (Test-Path -LiteralPath $BaselineFile -PathType Leaf)) {
        throw "Archived original file is missing: $RelativeBaselineFile"
    }
    if ((Get-DinoSha256 $BaselineFile) -ne $ExpectedSha) {
        throw "Archived original file changed: $RelativeBaselineFile"
    }
}
foreach ($ArchivedFile in (Get-ChildItem -LiteralPath $BaselineRoot -Recurse -File)) {
    if ($ArchivedFile.Name -eq "README.md" -or $ArchivedFile.Name -eq "SHA256SUMS") {
        continue
    }
    $RelativeArchivedFile = $ArchivedFile.FullName.Substring($BaselineRoot.Length + 1) -replace '\\', '/'
    if (-not $ManifestPaths.ContainsKey($RelativeArchivedFile)) {
        throw "Archived original file is not covered by SHA256SUMS: $RelativeArchivedFile"
    }
}
Write-Host "[OK] Original Windows baseline snapshot checksums."

if ($DryRun) {
    Write-Host "[DRY RUN] Gowin executable discovery skipped." -ForegroundColor Yellow
}
else {
    $GwSh = Resolve-DinoGowinTool "gw_sh.exe" $GowinHome
    $Programmer = Resolve-DinoGowinTool "programmer_cli.exe" $GowinHome

    $IdeDirectory = Split-Path -Parent (Split-Path -Parent $GwSh)
    $ResolvedGowinHome = Split-Path -Parent $IdeDirectory
    $DeviceCsv = Join-Path $IdeDirectory "data\device\device_info.csv"
    $DeviceData = Join-Path $IdeDirectory (
        "share\device\$script:DinoDevice\$script:DinoDevice.dat"
    )
    if (-not (Test-Path -LiteralPath $DeviceCsv -PathType Leaf)) {
        throw "Selected Gowin installation has no device database: $DeviceCsv"
    }
    $DeviceCsvText = [System.IO.File]::ReadAllText($DeviceCsv)
    if (-not $DeviceCsvText.Contains($script:DinoPart)) {
        throw "Selected Gowin installation does not support part $script:DinoPart. Set GOWIN_HOME to a complete Gowin Education installation."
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
    Write-Host "[OK] Device database contains $script:DinoPart (version $script:DinoDeviceVersion)."
}

Write-Host ""
Write-Host "PASS: Windows project environment is ready." -ForegroundColor Green
