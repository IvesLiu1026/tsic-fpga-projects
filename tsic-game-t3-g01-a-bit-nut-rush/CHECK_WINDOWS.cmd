@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0.vscode\check-windows.ps1" %*
exit /b %ERRORLEVEL%
