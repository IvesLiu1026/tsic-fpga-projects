[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Shared = Join-Path $Root "fpga\platform"
$Out = Join-Path ([IO.Path]::GetTempPath()) "world-ic-cup-rtl"
New-Item -ItemType Directory -Force -Path $Out | Out-Null

foreach ($Tool in @("node", "iverilog", "vvp")) {
    if (-not (Get-Command $Tool -ErrorAction SilentlyContinue)) {
        throw "$Tool was not found on PATH. See README-WINDOWS.md."
    }
}

function Invoke-Python([string[]]$Arguments) {
    if (Get-Command py -ErrorAction SilentlyContinue) {
        & py -3 @Arguments
    } elseif (Get-Command python -ErrorAction SilentlyContinue) {
        & python @Arguments
    } elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
        & python3 @Arguments
    } else {
        throw "Python 3 was not found."
    }
    if ($LASTEXITCODE -ne 0) { throw "Python command failed: $Arguments" }
}

function Invoke-Iverilog([string]$Top, [string]$Output, [string[]]$Sources, [switch]$IncludeProject) {
    $Arguments = @("-g2001", "-Wall")
    if ($IncludeProject) { $Arguments += @("-I", (Join-Path $Root "fpga\src")) }
    $Arguments += @("-s", $Top, "-o", $Output)
    $Arguments += $Sources
    & iverilog @Arguments
    if ($LASTEXITCODE -ne 0) { throw "iverilog failed for $Top" }
    & vvp $Output
    if ($LASTEXITCODE -ne 0) { throw "vvp failed for $Top" }
}

Invoke-Iverilog "input_mapper_tb" (Join-Path $Out "input_mapper.vvp") @(
    (Join-Path $Root "fpga\src\game\coinfall_input_mapper.v"),
    (Join-Path $Root "fpga\tests\input_mapper_tb.v")
) -IncludeProject

Invoke-Iverilog "video_timing_tb" (Join-Path $Out "video_timing.vvp") @(
    (Join-Path $Root "fpga\src\video\coinfall_video_timing_640x480.v"),
    (Join-Path $Root "fpga\tests\video_timing_tb.v")
)

Invoke-Iverilog "bcd_display_tb" (Join-Path $Out "bcd_display.vvp") @(
    (Join-Path $Shared "common\bin2bcd_seq.v"),
    (Join-Path $Root "fpga\src\game\coinfall_bcd_display.v"),
    (Join-Path $Root "fpga\tests\bcd_display_tb.v")
)

Invoke-Iverilog "bin2bcd_seq_tb" (Join-Path $Out "bin2bcd_seq.vvp") @(
    (Join-Path $Shared "common\bin2bcd_seq.v"),
    (Join-Path $Root "fpga\tests\bin2bcd_seq_tb.v")
)

Invoke-Iverilog "skill_roulette_tb" (Join-Path $Out "skill_roulette.vvp") @(
    (Join-Path $Root "fpga\src\game\coinfall_skill_roulette.v"),
    (Join-Path $Root "fpga\tests\skill_roulette_tb.v")
) -IncludeProject

Invoke-Iverilog "state_gameplay_tb" (Join-Path $Out "state_gameplay.vvp") @(
    (Join-Path $Root "fpga\src\game\coinfall_skill_roulette.v"),
    (Join-Path $Root "fpga\src\game\coinfall_state.v"),
    (Join-Path $Root "fpga\tests\state_gameplay_tb.v")
) -IncludeProject

Invoke-Iverilog "skill_combo_tb" (Join-Path $Out "skill_combo.vvp") @(
    (Join-Path $Root "fpga\src\game\coinfall_skill_roulette.v"),
    (Join-Path $Root "fpga\src\game\coinfall_state.v"),
    (Join-Path $Root "fpga\tests\skill_combo_tb.v")
) -IncludeProject

Invoke-Python @((Join-Path $Root "fpga\tools\build_font5x7.py"), "--check")
Invoke-Python @((Join-Path $Root "fpga\tools\build_message_rows.py"), "--check")

$VideoSources = @(
    (Join-Path $Shared "common\bin2bcd_seq.v"),
    (Join-Path $Root "fpga\src\common\font5x7_ascii_map.v"),
    (Join-Path $Root "fpga\src\common\font5x7_rom.v"),
    (Join-Path $Root "fpga\src\common\message_row_rom.v"),
    (Join-Path $Root "fpga\src\common\pet_index_rom.v"),
    (Join-Path $Root "fpga\src\game\coinfall_bcd_display.v"),
    (Join-Path $Root "fpga\src\game\coinfall_skill_roulette.v"),
    (Join-Path $Root "fpga\src\game\coinfall_state.v"),
    (Join-Path $Root "fpga\src\video\coinfall_video_timing_640x480.v"),
    (Join-Path $Root "fpga\src\video\coinfall_renderer.v"),
    (Join-Path $Root "fpga\src\video\coinfall_video_core.v")
)
& iverilog -g2001 -Wall -I (Join-Path $Root "fpga\src") -s coinfall_video_core `
    -o (Join-Path $Out "video_compile.vvp") @VideoSources
if ($LASTEXITCODE -ne 0) { throw "full video core compile failed" }

& node --check (Join-Path $Root "sim\game.js")
if ($LASTEXITCODE -ne 0) { throw "JavaScript syntax check failed" }
& node (Join-Path $Root "tests\simulator_smoke.cjs")
if ($LASTEXITCODE -ne 0) { throw "Browser simulator smoke test failed" }

Write-Host "PASS: Windows-native World IC Cup RTL and browser tests"
