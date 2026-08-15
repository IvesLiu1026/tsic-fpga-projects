[CmdletBinding()]
param(
    [string]$DeviceName = "USB Video",
    [ValidateRange(1, 7680)][int]$Width = 640,
    [ValidateRange(1, 4320)][int]$Height = 480,
    [ValidateRange(1, 240)][double]$Fps = 60,
    [switch]$ListDevices
)

$ErrorActionPreference = "Stop"
$Ffmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
$Ffplay = Get-Command ffplay -ErrorAction SilentlyContinue
if (-not $Ffmpeg -or -not $Ffplay) {
    throw "FFmpeg and ffplay must both be installed and available on PATH."
}

if ($ListDevices) {
    Write-Host "DirectShow video devices:"
    & $Ffmpeg.Source -hide_banner -list_devices true -f dshow -i dummy
    exit 0
}

Write-Host "Opening '$DeviceName' at ${Width}x${Height} @ $Fps FPS"
& $Ffplay.Source `
    -hide_banner -loglevel warning `
    -fflags nobuffer -flags low_delay -framedrop `
    -f dshow -video_size "${Width}x${Height}" -framerate $Fps `
    -i "video=$DeviceName" `
    -window_title "WORLD IC CUP - USB HDMI - PHYSICAL BUTTONS"

if ($LASTEXITCODE -ne 0) {
    throw "USB viewer failed. Run .\run-usb-capture.ps1 -ListDevices and pass the exact name with -DeviceName."
}
