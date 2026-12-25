@echo off
rem Double-click to run WinDriver Toolkit from this folder without installing it.
if not exist "%~dp0src\Gui\App.ps1" (
    echo Unzip the whole download first, then run Start.cmd from the unzipped folder.
    pause
    exit /b 1
)
start "" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0src\Gui\App.ps1"
