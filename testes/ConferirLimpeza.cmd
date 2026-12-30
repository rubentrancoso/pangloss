@echo off
chcp 65001 >nul
rem Primeira vez: guarda a foto de antes. Segunda vez: mostra o que mudou.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0conferir-limpeza.ps1"
pause
