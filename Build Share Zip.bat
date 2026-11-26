@echo off
rem Exports the game to build\HunterSim and zips it as HunterSim-v<version>-windows.zip for sharing.
rem The version (MAJOR.MINOR.PATCH) comes from config/version in project\project.godot - bump it before every build.
cd /d "%~dp0"
for /f "tokens=2 delims==" %%v in ('findstr /b "config/version=" project\project.godot') do set VER=%%~v
if "%VER%"=="" set VER=0.0.0
echo Building Hunter Sim v%VER%
if exist build\HunterSim rmdir /s /q build\HunterSim
mkdir build\HunterSim
"tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path project --export-release "Windows" "../build/HunterSim/HunterSim.exe"
copy /y project\CREDITS.md build\HunterSim\ >nul
copy /y "README - How to play.txt" build\HunterSim\ >nul
copy /y CHANGELOG.md build\HunterSim\ >nul
copy /y THIRD_PARTY_LICENSES.txt build\HunterSim\ >nul
copy /y share_extras\*.bat build\HunterSim\ >nul
if exist HunterSim-v%VER%-windows.zip del HunterSim-v%VER%-windows.zip
powershell -NoProfile -Command "Compress-Archive -Path 'build\HunterSim' -DestinationPath 'HunterSim-v%VER%-windows.zip'"
echo.
echo Done: HunterSim-v%VER%-windows.zip
pause
