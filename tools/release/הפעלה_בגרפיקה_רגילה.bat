@echo off
rem Starts the game with the regular (Compatibility) renderer and clears the high-graphics choice.
del /q "%APPDATA%\TrumdorPolice\graphics_override.cfg" 2>nul
start "" "%~dp0TrumdorPolice.exe" --rendering-method gl_compatibility
