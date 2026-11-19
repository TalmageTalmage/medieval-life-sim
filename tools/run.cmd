@echo off
rem Opens the game window (Phase 1a: the map, a free dev camera and the dev HUD).
rem Usage: tools\run.cmd [--seed=1] [--focus=x,y] [--zoom=0.35] [--paused] [--advance-hours=N] [--continue] [--no-save]
setlocal
if not defined GODOT_GUI set "GODOT_GUI=C:\Godot\Godot_v4.7.2-stable_win64.exe"
set "PROJECT=%~dp0..\game"
start "" "%GODOT_GUI%" --path "%PROJECT%" -- %*
