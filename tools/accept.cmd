@echo off
rem GDD section 42's checks that don't need the player (step 15b), in the real village: determinism,
rem saving, the ledger, light, rights, seasons, retail vs bulk and the cart, each seed run for a year
rem with scripted scenes in copies of the run. Prints each check and a verdict.
rem The stability, planner and trade checks are the survey's (tools\survey.cmd).
rem Usage: tools\accept.cmd [--seeds=1-4] [--days=16]
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
"%GODOT%" --headless --path "%PROJECT%" -s res://tests/acceptance.gd -- %*
exit /b %errorlevel%
