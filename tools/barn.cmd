@echo off
rem The burned-barn test (GDD section 42's success test, step 15): each seed run twice, the hamlet's barn
rem burned at noon on --burn-day in one, the days after compared (prices, buying in town, coin,
rem rationing, seed eaten, thefts, the town's price).
rem Usage: tools\barn.cmd [--seeds=1-4] [--burn-day=9] [--days=24]
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
"%GODOT%" --headless --path "%PROJECT%" -s res://tests/barn_test.gd -- %*
exit /b %errorlevel%
