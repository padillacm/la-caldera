@echo off
cd /d "%~dp0"
if not exist "motor\Godot_v4.8-stable_win64.exe" (
  echo Falta el motor. Descarga Godot 4.8 para Windows desde https://godotengine.org/download/archive/
  echo y copia Godot_v4.8-stable_win64.exe dentro de una carpeta llamada "motor", junto a este archivo.
  pause
  exit /b 1
)
if not exist "la-caldera\.godot\imported" (
  echo Preparando el juego por primera vez. Tarda unos segundos...
  "motor\Godot_v4.8-stable_win64.exe" --headless --path "la-caldera" --import >nul 2>&1
)
start "" "motor\Godot_v4.8-stable_win64.exe" --path "la-caldera"
