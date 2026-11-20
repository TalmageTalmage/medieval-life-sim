@echo off
rem Balance survey: runs several seeds for N days and prints who's alive, who died, prices, spoilage and coin.
rem Usage: tools\survey.cmd [--seeds=1-4] [--days=60] [--every=10] [--no-dry-loss] [--deaths]
rem   --no-dry-loss  summer dry spells cost the wheat nothing (to compare with and without)
rem   --deaths       list every death, not just the first few of each seed
rem   --theft        NPCs steal food when starving (off by default until the balance pass)
rem 60 days x 4 seeds takes a few minutes.
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
"%GODOT%" --headless --path "%PROJECT%" -s res://tests/survey.gd -- %*
exit /b %errorlevel%
