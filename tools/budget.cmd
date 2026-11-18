@echo off
rem Writes docs\economy-budget.md: every household's coin income, costs and work for one normal year at base prices.
rem Usage: tools\budget.cmd [--md=path\to\report.md]
setlocal
if not defined GODOT set "GODOT=C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
set "PROJECT=%~dp0..\game"
set "REPORT=%~dp0..\docs\economy-budget.md"
"%GODOT%" --headless --path "%PROJECT%" --import >nul 2>&1
if "%~1"=="" (
  "%GODOT%" --headless --path "%PROJECT%" -s res://tests/economy_budget.gd -- --md="%REPORT%"
) else (
  "%GODOT%" --headless --path "%PROJECT%" -s res://tests/economy_budget.gd -- %*
)
exit /b %errorlevel%
