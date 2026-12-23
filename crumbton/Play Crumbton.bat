@echo off
title Crumbton
rem Starts the game with the copy of Godot in your Downloads folder.
rem If you move Godot, change the path on the next line.
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot at:
  echo %GODOT%
  echo Open this file in Notepad and correct the path.
  pause
  exit /b 1
)
echo Getting the pictures ready. The first time takes a few seconds...
"%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --path "%~dp0."
