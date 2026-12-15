@echo off
setlocal
set "engine=%~dp0..\godot-master\bin\godot.windows.editor.x86_64.exe"
if not exist "%engine%" set "engine=godot"
start "" "%engine%" --path "%~dp0."
