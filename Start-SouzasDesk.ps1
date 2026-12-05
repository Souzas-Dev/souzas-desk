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
    Padrao: %LOCALAPPDATA%\SouzasDesk. O Iniciar-SouzasDesk.cmd usa a
    pasta "dados" ao lado da ferramenta (uso em pendrive).
.PARAMETER RetentionDays
    Ao iniciar, remove relatorios e logs arquivados do proprio Souzas Desk
    mais antigos que este numero de dias. 0 desativa. Padrao: 90.
.PARAMETER Technician
    Nome do tecnico ou empresa exibido nos relatorios HTML (opcional).
.EXAMPLE
    .\Start-SouzasDesk.ps1
.EXAMPLE
    .\Start-SouzasDesk.ps1 -DataFolder 'D:\Suporte\SouzasDesk' -Technician 'Souzas Dev'
#>
[CmdletBinding()]
param(
    [string]$DataFolder,

    [ValidateRange(0, 3650)]
    [int]$RetentionDays = 90,

    [ValidateLength(0, 80)]
    [string]$Technician
)

$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'O Souzas Desk requer Windows 10/11.'
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module -Name (Join-Path $ProjectRoot 'src\SouzasDesk.psd1') -Force -ErrorAction Stop

$AppVersion = Get-SDVersion
$LegalNotice = Get-SDLegalNotice
if (-not [string]::IsNullOrWhiteSpace($Technician)) {
    $Technician = $Technician.Trim()
}
if ([string]::IsNullOrWhiteSpace($DataFolder)) {
    $DataFolder = Get-SDDefaultDataFolder
}

# Ultima empresa atendida: evita digitar de novo a cada maquina.
$LastCompanyFile = Join-Path $DataFolder 'ultima-empresa.txt'

# Retencao: falha aqui nunca impede o uso do menu.
try {
    $null = Clear-SDOldData -DataFolder $DataFolder -RetentionDays $RetentionDays
}
catch {
    Write-Warning 'Nao foi possivel limpar relatorios e logs antigos.'
}

function Read-SDTextInput {
    param(
        [Parameter(Mandatory = $true)][string]$Prompt,
        [AllowEmptyString()][string]$Default = '',
        [int]$MaxLength = 80
    )

    $Shown = $Default
    if ([string]::IsNullOrWhiteSpace($Shown)) {
        $Shown = 'vazio'
    }
    $Value = [string](Read-Host ('{0} (padrao: {1})' -f $Prompt, (ConvertTo-SDPlainText $Shown)))
    $Value = $Value.Trim()
    if ([string]::IsNullOrWhiteSpace($Value)) {
        $Value = $Default
    }
    if ($Value.Length -gt $MaxLength) {
        $Value = $Value.Substring(0, $MaxLength).Trim()
    }
    return $Value
}

function Format-SDConsole {
    # Remove acentos dos textos antes de exibir no console do PS 5.1.
    param([Parameter(ValueFromPipeline = $true)][psobject]$InputObject)

    process {
        if ($null -eq $InputObject) {
            return
        }
        $Copy = [ordered]@{}
        foreach ($Property in $InputObject.PSObject.Properties) {
            $Value = $Property.Value
            if ($Value -is [string]) {
                $Value = ConvertTo-SDPlainText $Value
            }
            $Copy[$Property.Name] = $Value
        }
        [pscustomobject]$Copy
    }
}

function Get-SDLastCompany {
    if (Test-Path -LiteralPath $LastCompanyFile -PathType Leaf) {
        return ([string](Get-Content -LiteralPath $LastCompanyFile -Encoding UTF8 -TotalCount 1)).Trim()
    }
    return ''
}

function Save-SDLastCompany {
    param([string]$Company)

    if ([string]::IsNullOrWhiteSpace($Company)) {
        return
    }
    try {
        if (-not (Test-Path -LiteralPath $DataFolder -PathType Container)) {
            New-Item -Path $DataFolder -ItemType Directory -Force | Out-Null
        }
        Set-Content -LiteralPath $LastCompanyFile -Value $Company -Encoding UTF8
    }
    catch {
        Write-Warning 'Nao foi possivel lembrar o nome da empresa.'
    }
}

function Show-SDMenu {
    Clear-Host
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Host ('            SOUZAS DESK | v{0}' -f $AppVersion) -ForegroundColor Cyan
    Write-Host '          Windows Support Toolkit             ' -ForegroundColor Cyan
    Write-Host '                By Souzas Dev                 ' -ForegroundColor DarkCyan
    Write-Host '================================================' -ForegroundColor Cyan
    Write-Host '  [1]  Informacoes do sistema'
    Write-Host '  [2]  Configuracao de rede'
    Write-Host '  [3]  Teste de conectividade (ping)'
    Write-Host '  [4]  Exportar relatorio JSON (sem IP/usuario)'
    Write-Host '  [5]  Diagnostico de conectividade em etapas'
    Write-Host '  [6]  Teste de resolucao DNS'
    Write-Host '  [7]  Servicos do Windows'
    Write-Host '  [8]  Impressoras'
    Write-Host '  [9]  Drivers e dispositivos'
    Write-Host '  [10] Armazenamento'
    Write-Host '  [11] Eventos criticos recentes'
    Write-Host '  [12] Diagnostico completo + relatorio HTML'
    Write-Host '  [13] Relatorio consolidado da empresa'
    Write-Host '  [0]  Sair'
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
                Get-SDSystemInfo | Format-SDConsole | Format-List | Out-Host
            }
        }
        '2' {
            Invoke-SDMenuAction -ActionCode 'REDE' -Action {
                $Connections = @(Get-SDNetworkInfo)
                if ($Connections.Count -eq 0) {
                    Write-Host 'Nenhuma interface ativa com IPv4 foi encontrada.'
                }
                else {
                    $Connections | Format-SDConsole | Format-Table -AutoSize | Out-Host
                }
            }
        }
        '3' {
            Invoke-SDMenuAction -ActionCode 'PING' -Action {
                Write-Host 'Este teste envia pacotes ICMP para o destino digitado.'
                $Target = Read-SDTextInput -Prompt 'Host/IP' -Default '127.0.0.1'
                Test-SDConnectivity -Target $Target | Format-SDConsole | Format-List | Out-Host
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
        '5' {
            Invoke-SDMenuAction -ActionCode 'CONECTIVIDADE' -Action {
                Write-Host 'Testando adaptador, gateway, DNS, internet e HTTPS. Aguarde...'
                $Check = Invoke-SDConnectivityCheck
                $Check.Etapas | Format-SDConsole | Format-Table -AutoSize -Wrap | Out-Host
                $Color = 'Yellow'
                if ($Check.Conclusao.StartsWith('Conectividade OK', [StringComparison]::Ordinal)) {
                    $Color = 'Green'
                }
                Write-Host ('Conclusao: {0}' -f (ConvertTo-SDPlainText $Check.Conclusao)) -ForegroundColor $Color
            }
        }
        '6' {
            Invoke-SDMenuAction -ActionCode 'DNS' -Action {
                $Name = Read-SDTextInput -Prompt 'Nome a resolver' -Default 'www.microsoft.com'
                Test-SDDnsResolution -Name $Name | Format-SDConsole | Format-List | Out-Host
            }
        }
        '7' {
            Invoke-SDMenuAction -ActionCode 'SERVICOS' -Action {
                Write-Host 'Servicos principais:' -ForegroundColor Cyan
                Get-SDServiceStatus | Format-SDConsole | Format-Table -AutoSize | Out-Host
                $Stopped = @(Get-SDServiceStatus -AutomaticStopped)
                Write-Host ('Servicos automaticos parados: {0}' -f $Stopped.Count) -ForegroundColor Cyan
                if ($Stopped.Count -gt 0) {
                    $Stopped | Format-SDConsole | Select-Object -Property Servico, Descricao, Estado |
                        Format-Table -AutoSize | Out-Host
                    Write-Host 'Alguns servicos iniciam sob demanda e param sozinhos; avalie caso a caso.' -ForegroundColor DarkGray
                }
            }
        }
        '8' {
            Invoke-SDMenuAction -ActionCode 'IMPRESSORAS' -Action {
                $Printers = @(Get-SDPrinterInfo)
                if ($Printers.Count -eq 0) {
                    Write-Host 'Nenhuma impressora instalada.'
                }
                else {
                    $Printers | Format-SDConsole | Format-Table -AutoSize | Out-Host
                }
                Get-SDServiceStatus | Where-Object { $_.Servico -eq 'Spooler' } |
                    Format-SDConsole | Format-Table -AutoSize | Out-Host
            }
        }
        '9' {
            Invoke-SDMenuAction -ActionCode 'DRIVERS' -Action {
                $Problems = @(Get-SDDeviceProblem)
                if ($Problems.Count -eq 0) {
                    Write-Host 'Nenhum dispositivo com problema no Gerenciador de Dispositivos.' -ForegroundColor Green
                }
                else {
                    Write-Host 'Dispositivos com problema:' -ForegroundColor Yellow
                    $Problems | Format-SDConsole | Format-Table -AutoSize -Wrap | Out-Host
                }
                Write-Host 'Consultando inventario de drivers. Aguarde...'
                $Summary = Get-SDDriverSummary
                Write-Host ('Drivers: {0} | Sem assinatura: {1}' -f $Summary.TotalDrivers, $Summary.SemAssinatura)
                if ($Summary.SemAssinatura -gt 0) {
                    $Summary.ListaSemAssinatura | ForEach-Object { Write-Host ('  - {0}' -f (ConvertTo-SDPlainText $_)) -ForegroundColor Yellow }
                }
                Write-Host 'Drivers mais antigos:' -ForegroundColor Cyan
                $Summary.MaisAntigos | Format-SDConsole | Format-Table -AutoSize | Out-Host
            }
        }
        '10' {
            Invoke-SDMenuAction -ActionCode 'ARMAZENAMENTO' -Action {
                Get-SDStorageInfo | Format-SDConsole | Format-Table -AutoSize | Out-Host
                $Disks = @(Get-SDDiskHealth)
                if ($Disks.Count -gt 0) {
                    Write-Host 'Saude dos discos fisicos:' -ForegroundColor Cyan
                    $Disks | Format-SDConsole | Format-Table -AutoSize | Out-Host
                }
            }
        }
        '11' {
            Invoke-SDMenuAction -ActionCode 'EVENTOS' -Action {
                $Days = 7
                Write-Host ('Eventos criticos e de erro dos ultimos {0} dias:' -f $Days) -ForegroundColor Cyan
                $Events = @(Get-SDRecentEvent -Days $Days)
                if ($Events.Count -eq 0) {
                    Write-Host 'Nenhum evento critico ou de erro no periodo.' -ForegroundColor Green
                }
                else {
                    $Events | Get-SDEventSummary | Select-Object -First 15 | Format-SDConsole | Format-Table -AutoSize | Out-Host
                    Write-Host 'Mais recentes:' -ForegroundColor Cyan
                    $Events | Sort-Object -Property DataHora -Descending | Select-Object -First 10 | Format-SDConsole |
                        Format-Table -Property DataHora, Nivel, Origem, Id, Mensagem -AutoSize -Wrap | Out-Host
                }
            }
        }
        '12' {
            Invoke-SDMenuAction -ActionCode 'RELATORIO_HTML' -Action {
                $Company = Read-SDTextInput -Prompt 'Empresa atendida' -Default (Get-SDLastCompany)
                $Label = Read-SDTextInput -Prompt 'Identificacao desta maquina (ex.: Recepcao)' -MaxLength 40
                Save-SDLastCompany -Company $Company
                Write-Host 'Executando todos os diagnosticos. Isso pode levar ate um minuto...'
                $Summary = Get-SDDiagnosticSummary -ShowProgress -Company $Company -Label $Label
                $Alerts = @($Summary.Alertas)
                if ($Alerts.Count -eq 0) {
                    Write-Host 'Nenhum ponto de atencao encontrado.' -ForegroundColor Green
                }
                else {
                    Write-Host ('{0} ponto(s) de atencao:' -f $Alerts.Count) -ForegroundColor Yellow
                    foreach ($Alert in $Alerts) {
                        Write-Host ('  - {0}' -f (ConvertTo-SDPlainText $Alert.Mensagem)) -ForegroundColor Yellow
                        Write-Host ('    O que fazer: {0}' -f (ConvertTo-SDPlainText $Alert.Recomendacao)) -ForegroundColor DarkYellow
                    }
                }
                $ReportPath = Export-SDHtmlReport -Summary $Summary -DataFolder $DataFolder -Technician $Technician
                Write-Host ('Relatorio HTML criado em: {0}' -f $ReportPath) -ForegroundColor Green
                Write-Host 'O relatorio omite IP, nome do PC, usuario e mensagens de eventos.'
                if (-not [string]::IsNullOrWhiteSpace($Company)) {
                    Write-Host 'Depois de passar por todas as maquinas, use a opcao 13 para o relatorio da empresa.' -ForegroundColor DarkGray
                }
                $Open = [string](Read-Host 'Abrir o relatorio agora? (s/N)')
                if ($Open.Trim() -eq 's' -or $Open.Trim() -eq 'S') {
                    Invoke-Item -LiteralPath $ReportPath
                }
            }
        }
        '13' {
            Invoke-SDMenuAction -ActionCode 'RELATORIO_EMPRESA' -Action {
                $Saved = @(Get-SDSavedDiagnostic -DataFolder $DataFolder)
                $Companies = @($Saved | ForEach-Object { ([string]$_.Empresa).Trim() } |
                        Where-Object { $_ } | Sort-Object -Unique)
                if ($Companies.Count -eq 0) {
                    Write-Host 'Nenhum diagnostico com empresa encontrado nesta pasta de dados.' -ForegroundColor Yellow
                    Write-Host 'Execute a opcao 12 em cada maquina informando o nome da empresa.'
                    return
                }
                Write-Host 'Empresas com diagnosticos nesta pasta:' -ForegroundColor Cyan
                $Companies | ForEach-Object { Write-Host ('  - {0}' -f (ConvertTo-SDPlainText $_)) }
                $Default = Get-SDLastCompany
                if ([string]::IsNullOrWhiteSpace($Default)) {
                    $Default = $Companies[0]
                }
                $Company = Read-SDTextInput -Prompt 'Empresa' -Default $Default
                $ReportPath = Export-SDCompanyReport -DataFolder $DataFolder -Company $Company -Technician $Technician
                Write-Host ('Relatorio da empresa criado em: {0}' -f $ReportPath) -ForegroundColor Green
                $Open = [string](Read-Host 'Abrir o relatorio agora? (s/N)')
                if ($Open.Trim() -eq 's' -or $Open.Trim() -eq 'S') {
                    Invoke-Item -LiteralPath $ReportPath
                }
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
