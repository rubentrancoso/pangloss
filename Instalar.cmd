@echo off
chcp 65001 >nul
rem Abre a janela do instalador sem precisar do .exe.
start "" /min "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0app\janela-instalar.ps1"
