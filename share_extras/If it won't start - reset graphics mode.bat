@echo off
rem Puts the graphics mode back to Normal (use this if the game will not start after changing Settings - Graphics mode).
rem Your hunter, money and gear are not touched.
del "%APPDATA%\Godot\app_userdata\Hunter Sim\graphics.cfg" 2>nul
echo Graphics mode reset to Normal. Start HunterSim.exe again.
pause
