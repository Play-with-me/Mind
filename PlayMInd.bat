@echo off
setlocal
chcp 65001 >nul

set "PROJECT_DIR=%~dp0"
if "%PROJECT_DIR:~-1%"=="\" set "PROJECT_DIR=%PROJECT_DIR:~0,-1%"

set "GODOT_GUI=%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_GUI%" (
    for /f "delims=" %%I in ('where godot 2^>nul') do (
        set "GODOT_GUI=%%I"
        goto :found_godot
    )
    echo [LOI] Khong tim thay Godot 4.8 tai "%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe" hoac trong PATH.
    echo Vui long cai dat Godot 4.8 Stable roi thu lai.
    pause
    exit /b 1
)

:found_godot
if /i "%~1"=="--editor" (
    start "" "%GODOT_GUI%" --path "%PROJECT_DIR%" -e
) else (
    start "" "%GODOT_GUI%" --path "%PROJECT_DIR%"
)
exit /b 0
