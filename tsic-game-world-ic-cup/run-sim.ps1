[CmdletBinding()]
param(
    [ValidateRange(1, 65535)][int]$Port = 8892,
    [switch]$NoOpen
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Url = "http://127.0.0.1:$Port/sim/"

if (-not $NoOpen) {
    Start-Process $Url
}
Write-Host "World IC Cup: $Url"
Push-Location $Root
try {
    if (Get-Command py -ErrorAction SilentlyContinue) {
        & py -3 -m http.server $Port --bind 127.0.0.1
    } elseif (Get-Command python -ErrorAction SilentlyContinue) {
        & python -m http.server $Port --bind 127.0.0.1
    } elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
        & python3 -m http.server $Port --bind 127.0.0.1
    } else {
        throw "Python 3 was not found. Install it and enable the py launcher or add python to PATH."
    }
} finally {
    Pop-Location
}
