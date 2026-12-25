@echo off
rem Double-click to install WinDriver Toolkit. Windows asks for administrator approval.
if not exist "%~dp0install\Setup.ps1" (
    echo Unzip the whole download first, then run Setup.cmd from the unzipped folder.
    pause
    exit /b 1
)
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0install\Setup.ps1" %*
exit /b %ERRORLEVEL%
