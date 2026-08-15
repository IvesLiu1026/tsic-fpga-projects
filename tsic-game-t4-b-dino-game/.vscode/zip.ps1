[CmdletBinding()]
param(
    [string]$OutputPath,
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot ".."))
$ProjectName = "T4-B-DINO-GAME-Windows"
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $Desktop = [Environment]::GetFolderPath("Desktop")
    $OutputPath = Join-Path $Desktop "${ProjectName}_${Timestamp}.zip"
}
$OutputPath = [System.IO.Path]::GetFullPath($OutputPath)
if ([System.IO.Path]::GetExtension($OutputPath) -ne ".zip") {
    throw "OutputPath must end in .zip"
}

$OutputParent = Split-Path -Parent $OutputPath
if (-not (Test-Path -LiteralPath $OutputParent -PathType Container)) {
    New-Item -ItemType Directory -Path $OutputParent -Force | Out-Null
}

$TempRoot = Join-Path (
    [System.IO.Path]::GetTempPath()
) ("t4-b-dino-windows-" + [Guid]::NewGuid().ToString("N"))
$StageDirectory = Join-Path $TempRoot $ProjectName
$ExcludedRootItems = @(
    ".git",
    ".agents",
    ".slang",
    "build",
    "node_modules",
    "release",
    "__MACOSX"
)

New-Item -ItemType Directory -Path $StageDirectory -Force | Out-Null
try {
    Get-ChildItem -LiteralPath $Root -Force |
        Where-Object {
            $ExcludedRootItems -notcontains $_.Name -and
            $_.Extension -ne ".zip" -and
            $_.FullName -ne $OutputPath
        } |
        ForEach-Object {
            Copy-Item -LiteralPath $_.FullName `
                -Destination $StageDirectory `
                -Recurse `
                -Force
        }

    @(
        Get-ChildItem -LiteralPath $StageDirectory -Recurse -Force |
            Where-Object {
                $_.Name -eq ".DS_Store" -or $_.Name -eq "__MACOSX"
            }
    ) | Sort-Object FullName -Descending | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force
    }

    foreach ($RequiredRelative in @(
        ".vscode\tasks.json",
        ".vscode\run.ps1",
        ".vscode\build-dino.ps1",
        ".vscode\check-dino-assets.ps1",
        ".vscode\program-dino.ps1",
        "windows\original-baseline\SHA256SUMS",
        "src\top.v",
        "src\hdmi_coin.cst",
        "src\hdmi_coin.sdc",
        "src\assets\dino_skin_4bpp.mem",
        "src\assets\dino_object_4bpp.mem",
        "src\assets\dino_message_1bpp.mem",
        "dino_game.gprj",
        "tools\build_dino_assets.py",
        "CHECK_WINDOWS.cmd",
        "RUN_WINDOWS.cmd",
        "FLASH_WINDOWS.cmd"
    )) {
        $RequiredPath = Join-Path $StageDirectory $RequiredRelative
        if (-not (Test-Path -LiteralPath $RequiredPath -PathType Leaf)) {
            throw "Portable ZIP staging is missing: $RequiredRelative"
        }
    }

    if ($DryRun) {
        Write-Host "DRY RUN: portable staging passed: $StageDirectory"
        return
    }

    if (Test-Path -LiteralPath $OutputPath) {
        Remove-Item -LiteralPath $OutputPath -Force
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory(
        $TempRoot,
        $OutputPath,
        [System.IO.Compression.CompressionLevel]::Optimal,
        $false
    )

    $Hash = (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $HashPath = $OutputPath + ".sha256"
    $Encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText(
        $HashPath,
        "$Hash  $([System.IO.Path]::GetFileName($OutputPath))`n",
        $Encoding
    )
    Write-Host "Created ZIP: $OutputPath"
    Write-Host "SHA-256:    $Hash"
    Write-Host "Checksum:   $HashPath"
}
finally {
    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force
    }
}
