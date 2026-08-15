[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BuildDirectory,
    [switch]$StrictTarget
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

function ConvertFrom-ReportHtml {
    param([string]$Value)
    $WithoutTags = [regex]::Replace($Value, '<[^>]+>', ' ')
    return [regex]::Replace($WithoutTags, '\s+', ' ').Trim()
}

function Get-ResourceValue {
    param(
        [string]$Html,
        [string]$Name
    )
    $Pattern = '<td class="label">\s*(?:<b>)?' +
        [regex]::Escape($Name) +
        '(?:</b>)?\s*</td>\s*<td>(.*?)</td>\s*<td>(.*?)</td>'
    $Options = [System.Text.RegularExpressions.RegexOptions]::Singleline -bor
        [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
    $Match = [regex]::Match($Html, $Pattern, $Options)
    if (-not $Match.Success) {
        return $null
    }
    $Usage = ConvertFrom-ReportHtml $Match.Groups[1].Value
    $Utilization = ConvertFrom-ReportHtml $Match.Groups[2].Value
    $PercentMatch = [regex]::Match($Utilization, '(\d+)')
    $Percent = -1
    if ($PercentMatch.Success) {
        $Percent = [int]$PercentMatch.Groups[1].Value
    }
    return [pscustomobject]@{
        Usage = $Usage
        Percent = $Percent
    }
}

function Get-CountValue {
    param(
        [string]$Html,
        [string]$Label
    )
    $Pattern = [regex]::Escape($Label) + '</td>\s*<td>(\d+)</td>'
    $Match = [regex]::Match(
        $Html,
        $Pattern,
        [System.Text.RegularExpressions.RegexOptions]::Singleline
    )
    if ($Match.Success) {
        return [int]$Match.Groups[1].Value
    }
    return -1
}

function Get-TableRows {
    param(
        [string]$Html,
        [string]$Anchor
    )
    $Pattern = '<a name="' + [regex]::Escape($Anchor) +
        '"[^>]*>.*?</a>.*?<table[^>]*>(.*?)</table>'
    $Options = [System.Text.RegularExpressions.RegexOptions]::Singleline -bor
        [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
    $TableMatch = [regex]::Match($Html, $Pattern, $Options)
    $Rows = New-Object System.Collections.Generic.List[object]
    if (-not $TableMatch.Success) {
        return $Rows.ToArray()
    }
    foreach ($RowMatch in [regex]::Matches(
        $TableMatch.Groups[1].Value,
        '<tr>(.*?)</tr>',
        $Options
    )) {
        $Cells = New-Object System.Collections.Generic.List[string]
        foreach ($CellMatch in [regex]::Matches(
            $RowMatch.Groups[1].Value,
            '<td[^>]*>(.*?)</td>',
            $Options
        )) {
            $Cells.Add((ConvertFrom-ReportHtml $CellMatch.Groups[1].Value))
        }
        if ($Cells.Count -gt 0) {
            $Rows.Add($Cells.ToArray())
        }
    }
    return $Rows.ToArray()
}

function Get-MinimumSlack {
    param(
        [string]$Html,
        [string]$Anchor,
        [int]$Column
    )
    $Values = New-Object System.Collections.Generic.List[double]
    foreach ($Row in (Get-TableRows $Html $Anchor)) {
        if ($Row.Count -gt $Column) {
            $Parsed = 0.0
            if ([double]::TryParse(
                $Row[$Column],
                [System.Globalization.NumberStyles]::Float,
                [System.Globalization.CultureInfo]::InvariantCulture,
                [ref]$Parsed
            )) {
                $Values.Add($Parsed)
            }
        }
    }
    if ($Values.Count -eq 0) {
        return $null
    }
    return ($Values | Measure-Object -Minimum).Minimum
}

$PnrDirectory = Join-Path $BuildDirectory "impl\pnr"
$SynthesisDirectory = Join-Path $BuildDirectory "impl\gwsynthesis"
$ReportFile = Get-ChildItem -LiteralPath $PnrDirectory -Filter "*.rpt.html" -File |
    Select-Object -First 1
$TimingFile = Get-ChildItem -LiteralPath $PnrDirectory -Filter "*_tr_content.html" -File |
    Select-Object -First 1
$SynthesisFile = $null
if (Test-Path -LiteralPath $SynthesisDirectory -PathType Container) {
    $SynthesisFile = Get-ChildItem -LiteralPath $SynthesisDirectory -Filter "*_syn.rpt.html" -File |
        Select-Object -First 1
}
if ($null -eq $ReportFile -or $null -eq $TimingFile) {
    throw "Official Gowin P&R reports are missing under $PnrDirectory"
}

$Report = [System.IO.File]::ReadAllText($ReportFile.FullName)
$Timing = [System.IO.File]::ReadAllText($TimingFile.FullName)
$Synthesis = ""
if ($null -ne $SynthesisFile) {
    $Synthesis = [System.IO.File]::ReadAllText($SynthesisFile.FullName)
}

$Resources = @{}
foreach ($Name in @("Logic", "Register", "CLS", "BSRAM", "DSP")) {
    $Value = Get-ResourceValue $Report $Name
    if ($null -eq $Value -and -not [string]::IsNullOrEmpty($Synthesis)) {
        $Value = Get-ResourceValue $Synthesis $Name
    }
    $Resources[$Name] = $Value
}
if ($null -eq $Resources["BSRAM"]) {
    $Resources["BSRAM"] = [pscustomobject]@{ Usage = "0/10"; Percent = 0 }
}
if ($null -eq $Resources["DSP"]) {
    $Resources["DSP"] = [pscustomobject]@{ Usage = "0/16"; Percent = 0 }
}

foreach ($Name in @("Logic", "Register", "CLS", "BSRAM", "DSP")) {
    $Value = $Resources[$Name]
    if ($null -eq $Value) {
        Write-Host ("{0,-9} unavailable" -f $Name)
    }
    else {
        Write-Host ("{0,-9} {1,-18} {2,3}%" -f $Name, $Value.Usage, $Value.Percent)
    }
}

$PixelPattern =
    '<td>\s*(?:[^<]*/)?u_div/clkdiv_inst/CLKOUT\.default_gen_clk\s*</td>' +
    '\s*<td>25\.200\(MHz\)</td>\s*<td[^>]*>(.*?)</td>'
$PixelMatch = [regex]::Match(
    $Timing,
    $PixelPattern,
    [System.Text.RegularExpressions.RegexOptions]::Singleline
)
$Fmax = 0.0
if ($PixelMatch.Success) {
    $FmaxMatch = [regex]::Match(
        (ConvertFrom-ReportHtml $PixelMatch.Groups[1].Value),
        '([0-9.]+)\(MHz\)'
    )
    if ($FmaxMatch.Success) {
        $Fmax = [double]::Parse(
            $FmaxMatch.Groups[1].Value,
            [System.Globalization.CultureInfo]::InvariantCulture
        )
    }
}

$Setup = Get-CountValue $Timing "Numbers of Setup Violated Endpoints"
$Hold = Get-CountValue $Timing "Numbers of Hold Violated Endpoints"
$Recovery = Get-MinimumSlack $Timing "Recovery_Slack_Table" 1
$Removal = Get-MinimumSlack $Timing "Removal_Slack_Table" 1
$Tns = Get-MinimumSlack $Timing "Total_Negative_Slack_Report" 2

Write-Host ("Pixel Fmax {0:F3} MHz (required 25.200, preferred 30.000)" -f $Fmax)
Write-Host "Violations setup=$Setup hold=$Hold"
if ($null -ne $Recovery -and $null -ne $Removal) {
    Write-Host ("Reset slack  recovery={0:F3} ns removal={1:F3} ns" -f $Recovery, $Removal)
}
else {
    Write-Host "Reset slack  unavailable"
}
if ($null -ne $Tns) {
    Write-Host ("TNS          minimum={0:F3} ns" -f $Tns)
}
else {
    Write-Host "TNS          unavailable"
}

$Failures = New-Object System.Collections.Generic.List[string]
if ($Setup -ne 0 -or $Hold -ne 0) {
    $Failures.Add("setup/hold violated endpoints are non-zero")
}
if ($Fmax -lt 25.2) {
    $Failures.Add("pixel clock does not meet 25.2 MHz")
}
if ($StrictTarget -and $Fmax -lt 30.0) {
    $Failures.Add("pixel clock misses the 30 MHz safety target")
}
if ($null -eq $Recovery -or $null -eq $Removal) {
    $Failures.Add("recovery/removal timing tables are missing")
}
elseif ($Recovery -lt 0 -or $Removal -lt 0) {
    $Failures.Add("reset recovery/removal has negative slack")
}
if ($null -eq $Tns) {
    $Failures.Add("TNS table is missing")
}
elseif ($Tns -lt 0) {
    $Failures.Add("TNS is negative")
}
foreach ($Name in @("Logic", "CLS")) {
    if ($null -eq $Resources[$Name]) {
        $Failures.Add("$Name utilization is unavailable")
    }
    elseif ($Resources[$Name].Percent -gt 90) {
        $Failures.Add("$Name exceeds the 90 percent safety ceiling")
    }
}
foreach ($ResourceLimit in @(
    [pscustomobject]@{ Name = "BSRAM"; Limit = 10 },
    [pscustomobject]@{ Name = "DSP"; Limit = 16 }
)) {
    $Value = $Resources[$ResourceLimit.Name]
    if ($null -ne $Value) {
        $UsedMatch = [regex]::Match($Value.Usage, '(\d+)')
        if ($UsedMatch.Success -and
            [int]$UsedMatch.Groups[1].Value -gt $ResourceLimit.Limit) {
            $Failures.Add(
                "$($ResourceLimit.Name) exceeds the $($ResourceLimit.Limit)-block device limit"
            )
        }
    }
}

if ($Failures.Count -gt 0) {
    foreach ($Failure in $Failures) {
        Write-Host "ERROR: $Failure" -ForegroundColor Red
    }
    throw "Gowin report gate failed."
}

Write-Host "PASS: Gowin resource and timing gates."
