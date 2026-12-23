@echo off
title Hostile Takeover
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
cd /d "%~dp0"
if not exist "assets\art\sizes.json" (
  echo Unpacking the art. This only happens once...
  tar -xf art.zip
)
if not exist "assets\art\sizes.json" (
  echo Could not unpack art.zip. Right-click it, choose Extract All, and pick this folder.
  pause
  exit /b 1
)
if not exist "assets\art\held.json" (
  echo Unpacking the new art. This only happens once...
  tar -xf art2.zip
)
if not exist "assets\art\held.json" (
  echo Could not unpack art2.zip. Right-click it, choose Extract All, and pick this folder.
  pause
  exit /b 1
)
echo Getting things ready. The first time can take a minute...
"%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --path "%~dp0."
