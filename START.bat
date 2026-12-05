@echo off
chcp 65001 >nul
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
    python main.py %*
) else (
    py -3 main.py %*
)
if errorlevel 1 echo Check Python, Pillow, FFmpeg and VOICEVOX.
pause
