@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0.vscode\run.ps1" %*
exit /b %ERRORLEVEL%
