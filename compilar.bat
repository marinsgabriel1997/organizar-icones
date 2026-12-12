@echo off
rem Compila icones.exe (com janela) e icones-silencioso.exe (sem janela, para a inicializacao).
rem Usa o compilador C# que ja vem no Windows (.NET Framework 4).
cd /d "%~dp0"
set CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe
"%CSC%" -nologo -codepage:65001 -r:System.Drawing.dll -out:icones.exe icones.cs secoes.cs || exit /b 1
"%CSC%" -nologo -codepage:65001 -r:System.Drawing.dll -target:winexe -out:icones-silencioso.exe icones.cs secoes.cs || exit /b 1
echo Compilado.
