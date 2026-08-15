[CmdletBinding()]
param([switch]$DryRun)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

if ($DryRun) {
    Write-Host "DRY RUN: Start-Process microsoft.windows.camera:"
    return
}

Start-Process -FilePath "microsoft.windows.camera:" -ErrorAction Stop
Write-Host "Opened Windows Camera. Select the USB HDMI capture device if needed."
