@echo off
chcp 65001 >nul
title Kizil Vadi - Asset Indirici
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0indir.ps1" %*
echo.
pause
