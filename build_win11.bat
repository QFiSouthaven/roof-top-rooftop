@echo off
echo Exporting Azeroth Cover Arena for Windows 11 (x86_64)...
if not exist "build\win11" mkdir "build\win11"
godot --headless --export-release "Windows 11 Desktop" "build/win11/AzerothCoverArena.exe"
if %ERRORLEVEL% NEQ 0 (
    echo Export failed! Ensure Godot 4.8 is in PATH and Windows Desktop export templates are installed.
    exit /b 1
)
echo Done! Executable created at build\win11\AzerothCoverArena.exe
pause
