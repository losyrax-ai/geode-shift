@echo off
rem Lance le prototype avec le Godot du dossier Telechargements.
set "DOSSIER=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe"
set "GODOT=%DOSSIER%\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot introuvable : %GODOT%
  echo Ouvre plutot le dossier prototype depuis Godot 4.8, puis appuie sur F5.
  pause
  exit /b 1
)
rem Une copie toute neuve du depot n a pas encore ses sons prepares.
if not exist "%~dp0prototype\.godot\imported" (
  echo Premiere ouverture : preparation des sons, quelques secondes...
  "%DOSSIER%\Godot_v4.8-stable_win64_console.exe" --headless --path "%~dp0prototype" --import >nul 2>&1
)
start "" "%GODOT%" --path "%~dp0prototype"
