@echo off
rem Runs every unit test in game/tests/unit headlessly. Exit code 1 on any failure.
rem Usage: tools\test.cmd [--filter=text]
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
"%GODOT%" --headless --path "%PROJECT%" -s res://tests/run_tests.gd -- %*
exit /b %errorlevel%
