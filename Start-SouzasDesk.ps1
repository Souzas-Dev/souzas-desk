#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Souzas Desk - menu de diagnosticos para Windows.
.DESCRIPTION
    Ponto de entrada. Importa o modulo SouzasDesk e exibe opcoes de leitura/diagnostico.
    Nao requer elevacao e nao modifica configuracoes do Windows.
.PARAMETER DataFolder
    Pasta onde relatorios e logs sao gravados.
    Padrao: %LOCALAPPDATA%\SouzasDesk.
.EXAMPLE
    .\Start-SouzasDesk.ps1
.EXAMPLE
    .\Start-SouzasDesk.ps1 -DataFolder 'D:\Suporte\SouzasDesk'
#>
[CmdletBinding()]
param(
    [string]$DataFolder
)

$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'O Souzas Desk requer Windows 10/11.'
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module -Name (Join-Path $ProjectRoot 'src\SouzasDesk.psd1') -Force -ErrorAction Stop

$AppVersion = Get-SDVersion
$LegalNotice = Get-SDLegalNotice
if ([string]::IsNullOrWhiteSpace($DataFolder)) {
    $DataFolder = Get-SDDefaultDataFolder
}

function Show-SDMenu {
    Clear-Host
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Host ('            SOUZAS DESK | v{0}' -f $AppVersion) -ForegroundColor Cyan
    Write-Host '          Windows Support Toolkit             ' -ForegroundColor Cyan
    Write-Host '                By Souzas Dev                 ' -ForegroundColor DarkCyan
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Host '  [1] Informacoes do sistema'
    Write-Host '  [2] Configuracao de rede'
    Write-Host '  [3] Teste de conectividade (ping)'
    Write-Host '  [4] Exportar relatorio JSON (sem IP/usuario)'
    Write-Host '  [0] Sair'
    Write-Host '------------------------------------------------'
    Write-Host 'Modo: diagnostico (sem alteracoes no Windows)' -ForegroundColor Green
    Write-Host ('Dados locais: {0}' -f $DataFolder) -ForegroundColor DarkGray
    Write-Host '------------------------------------------------'
    foreach ($Line in $LegalNotice) {
        Write-Host $Line -ForegroundColor DarkGray
    }
    Write-Host ''
}

function Invoke-SDMenuAction {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ActionCode,

        [Parameter(Mandatory = $true)]
        [scriptblock]$Action
    )

    Invoke-SDAction -ActionCode $ActionCode -Action $Action -DataFolder $DataFolder

    [void](Read-Host 'Pressione Enter para voltar ao menu')
}

while ($true) {
    Show-SDMenu
    $Option = (Read-Host 'Escolha uma opcao').Trim()

    switch ($Option) {
        '1' {
            Invoke-SDMenuAction -ActionCode 'SISTEMA' -Action {
                Get-SDSystemInfo | Format-List | Out-Host
            }
        }
        '2' {
            Invoke-SDMenuAction -ActionCode 'REDE' -Action {
                $Connections = @(Get-SDNetworkInfo)
                if ($Connections.Count -eq 0) {
                    Write-Host 'Nenhuma interface ativa com IPv4 foi encontrada.'
                }
                else {
                    $Connections | Format-Table -AutoSize | Out-Host
                }
            }
        }
        '3' {
            Invoke-SDMenuAction -ActionCode 'PING' -Action {
                Write-Host 'Este teste envia pacotes ICMP para o destino digitado.'
                $Target = (Read-Host 'Host/IP (padrao: 127.0.0.1)').Trim()
                if ([string]::IsNullOrWhiteSpace($Target)) {
                    $Target = '127.0.0.1'
                }
                Test-SDConnectivity -Target $Target | Format-List | Out-Host
            }
        }
        '4' {
            Invoke-SDMenuAction -ActionCode 'RELATORIO' -Action {
                $Info = Get-SDSystemInfo
                $Connections = @(Get-SDNetworkInfo)
                $ReportPath = Export-SDReport -SystemInfo $Info -NetworkInfo $Connections -DataFolder $DataFolder
                Write-Host ('Relatorio criado em: {0}' -f $ReportPath) -ForegroundColor Green
                Write-Host 'O relatorio omite IP, nome do PC e usuario.'
            }
        }
        '0' {
            Write-Host 'Encerrando Souzas Desk. Ate mais!'
            return
        }
        default {
            Write-Warning 'Opcao invalida.'
            [void] (Read-Host 'Pressione Enter para tentar novamente')
        }
    }
}
