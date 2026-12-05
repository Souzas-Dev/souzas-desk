@echo off
REM SPDX-License-Identifier: GPL-3.0-only
REM Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
REM Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
REM
REM Abre o Souzas Desk com dois cliques.
REM -ExecutionPolicy Bypass vale somente para este processo do PowerShell:
REM nao altera a politica de execucao do Windows. Politicas definidas por
REM Group Policy (computadores gerenciados) continuam valendo.
REM Os relatorios e logs ficam na pasta "dados" ao lado deste arquivo,
REM para que nada fique no computador atendido quando usado em pendrive.
setlocal
REM Aberto a partir do PowerShell 7, o Windows PowerShell 5.1 herdaria os
REM caminhos de modulo do 7. Sem a variavel, o 5.1 usa os proprios caminhos.
set "PSModulePath="
set "SD_ROOT=%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SD_ROOT%Start-SouzasDesk.ps1" -DataFolder "%SD_ROOT%dados" %*
if errorlevel 1 pause
endlocal
