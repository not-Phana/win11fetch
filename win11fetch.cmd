@echo off
setlocal
chcp 65001 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0win11fetch.ps1" -CallerShell "Command Prompt (cmd.exe)" %*
