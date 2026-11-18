@echo off
rem Opens the project in the Godot editor.
setlocal
if not defined GODOT_GUI set "GODOT_GUI=C:\Godot\Godot_v4.7.2-stable_win64.exe"
start "" "%GODOT_GUI%" --editor --path "%~dp0..\game"
