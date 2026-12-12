@echo off
rem Coloca cada icone de volta na posicao gravada em layout.txt.
cd /d "%~dp0"
icones.exe restaurar layout.txt
pause
