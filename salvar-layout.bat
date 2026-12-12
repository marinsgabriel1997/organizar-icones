@echo off
rem Grava a posicao atual dos icones como o layout oficial (o anterior vira layout-anterior.txt).
cd /d "%~dp0"
if exist layout.txt copy /y layout.txt layout-anterior.txt >nul
icones.exe salvar layout.txt
pause
