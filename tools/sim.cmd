@echo off
rem Runs the simulation headlessly for N days and checks it. Exit code 1 on any failure.
rem Usage: tools\sim.cmd [--seed=1] [--days=3] [--twin] [--churn] [--csv=path\to\stats.csv]
rem   --twin   run a second world from the same seed alongside and compare daily hashes
rem   --churn  add a test system that changes random tiles, so the hashes have something to compare
rem   --theft  NPCs steal food when starving (off by default until the balance pass)
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
"%GODOT%" --headless --path "%PROJECT%" -s res://tests/headless_sim.gd -- %*
exit /b %errorlevel%
