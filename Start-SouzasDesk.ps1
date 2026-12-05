#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Souzas Desk - menu de diagnosticos para Windows.
.DESCRIPTION
    Ponto de entrada. Importa o modulo SouzasDesk e exibe opcoes de leitura/diagnostico.
    As opcoes 1 a 13 sao somente leitura e nao requerem elevacao.
    A opcao 14 (assistente de reparo) altera o Windows: mostra a simulacao,
    exige digitar SIM e, quando o reparo pede, administrador.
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

# Definido pelo assistente de reparo quando reabre o Souzas Desk como administrador.
$script:ExitAfterAction = $false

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
    Write-Host '  [14] Assistente de reparo (ALTERA o Windows)' -ForegroundColor Yellow
    Write-Host '  [0]  Sair'
    Write-Host '------------------------------------------------'
    Write-Host 'Opcoes 1 a 13: somente leitura. Opcao 14: reparos com confirmacao.' -ForegroundColor Green
    $Mode = 'usuario comum'
    if (Test-SDAdministrator) { $Mode = 'ADMINISTRADOR' }
    Write-Host ('Sessao: {0}' -f $Mode) -ForegroundColor DarkGray
    Write-Host ('Dados locais: {0}' -f $DataFolder) -ForegroundColor DarkGray
    Write-Host '------------------------------------------------'
    foreach ($Line in $LegalNotice) {
        Write-Host $Line -ForegroundColor DarkGray
    }
    Write-Host ''
}

function Read-SDChoice {
    # Le um numero entre 1 e Max; 0 ou vazio cancela (retorna 0).
    param([Parameter(Mandatory = $true)][string]$Prompt, [Parameter(Mandatory = $true)][int]$Max)

    $Text = ([string](Read-Host $Prompt)).Trim()
    $Number = 0
    if ([int]::TryParse($Text, [ref]$Number) -and $Number -ge 1 -and $Number -le $Max) {
        return $Number
    }
    return 0
}

function Confirm-SDTyped {
    # Exige que o usuario digite SIM (maiusculas) para continuar.
    param([Parameter(Mandatory = $true)][string]$Prompt)
    return ([string](Read-Host $Prompt)).Trim() -ceq 'SIM'
}

function Open-SDElevatedSession {
    # Reabre o Souzas Desk como administrador (o Windows mostra o aviso do UAC).
    $Arguments = @('-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', (ConvertTo-SDCommandArgument $PSCommandPath),
        '-DataFolder', (ConvertTo-SDCommandArgument $DataFolder))
    if (-not [string]::IsNullOrWhiteSpace($Technician)) {
        $Arguments += @('-Technician', (ConvertTo-SDCommandArgument $Technician))
    }
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $Arguments -Verb RunAs -ErrorAction Stop | Out-Null
        return $true
    }
    catch {
        Write-Warning 'A elevacao foi cancelada ou recusada.'
        return $false
    }
}

function Invoke-SDRepairAssistant {
    Write-Host 'ASSISTENTE DE REPARO' -ForegroundColor Yellow
    Write-Host 'Os reparos ALTERAM o Windows. Cada um mostra a simulacao antes e so executa se voce digitar SIM.'
    Write-Host 'Obtenha autorizacao do responsavel pelo computador antes de continuar.' -ForegroundColor Yellow

    $IsAdmin = Test-SDAdministrator
    if (-not $IsAdmin) {
        Write-Host ''
        Write-Host 'Esta sessao nao e de administrador: so a limpeza de temporarios do usuario esta disponivel.' -ForegroundColor Yellow
        $Answer = ([string](Read-Host 'Reabrir o Souzas Desk como administrador? (s/N)')).Trim()
        if ($Answer -eq 's' -or $Answer -eq 'S') {
            if (Open-SDElevatedSession) {
                Write-Host 'Uma nova janela de administrador foi aberta. Esta janela sera fechada.'
                $script:ExitAfterAction = $true
                return
            }
        }
    }

    Write-Host ''
    Write-Host 'Analisando o computador para sugerir reparos. Aguarde...'
    $Summary = Get-SDDiagnosticSummary -ShowProgress
    $Suggested = @(Get-SDRepairSuggestion -Summary $Summary)
    $Catalog = @(Get-SDRepairCatalog)

    Write-Host ''
    Write-Host 'Reparos disponiveis:' -ForegroundColor Cyan
    for ($Index = 0; $Index -lt $Catalog.Count; $Index++) {
        $Item = $Catalog[$Index]
        $Flags = New-Object System.Collections.ArrayList
        [void]$Flags.Add(('risco {0}' -f (ConvertTo-SDPlainText $Item.Risco).ToLowerInvariant()))
        if ($Item.RequerAdmin) { [void]$Flags.Add('admin') }
        if ($Item.Reinicio) { [void]$Flags.Add('exige reiniciar') }
        $Mark = ''
        $Color = 'Gray'
        if (@($Suggested | Where-Object { $_.Id -eq $Item.Id }).Count -gt 0) {
            $Mark = ' <- SUGERIDO'
            $Color = 'Yellow'
        }
        if ($Item.RequerAdmin -and -not $IsAdmin) {
            $Color = 'DarkGray'
        }
        Write-Host ('  [{0}] {1} ({2}){3}' -f ($Index + 1), (ConvertTo-SDPlainText $Item.Nome), ($Flags -join ', '), $Mark) -ForegroundColor $Color
    }
    foreach ($Suggestion in $Suggested) {
        Write-Host ('  Motivo da sugestao {0}: {1}' -f $Suggestion.Id, (ConvertTo-SDPlainText $Suggestion.Motivo)) -ForegroundColor DarkYellow
    }

    $Choice = Read-SDChoice -Prompt 'Escolha o reparo (0 para voltar)' -Max $Catalog.Count
    if ($Choice -eq 0) {
        return
    }
    $Repair = $Catalog[$Choice - 1]
    Write-Host ''
    Write-Host (ConvertTo-SDPlainText $Repair.Nome) -ForegroundColor Cyan
    Write-Host ('O que faz: {0}' -f (ConvertTo-SDPlainText $Repair.OQueFaz))
    Write-Host ('Risco: {0} | Administrador: {1} | Reinicio: {2} | Tempo: {3}' -f (ConvertTo-SDPlainText $Repair.Risco),
        $(if ($Repair.RequerAdmin) { 'sim' } else { 'nao' }), $(if ($Repair.Reinicio) { 'sim' } else { 'nao' }), (ConvertTo-SDPlainText $Repair.Tempo))

    if ($Repair.RequerAdmin -and -not $IsAdmin) {
        Write-Warning 'Este reparo exige administrador. Use a opcao 14 novamente e aceite reabrir como administrador.'
        return
    }

    $Target = ''
    $IncludeRecycleBin = $false
    switch ($Repair.Id) {
        'INICIAR_SERVICO' {
            $Services = @(Get-SDRepairableService)
            if ($Services.Count -eq 0) {
                Write-Host 'Nenhum servico automatico parado.' -ForegroundColor Green
                return
            }
            for ($Index = 0; $Index -lt $Services.Count; $Index++) {
                Write-Host ('  [{0}] {1} - {2}' -f ($Index + 1), $Services[$Index].Servico, (ConvertTo-SDPlainText $Services[$Index].Descricao))
            }
            Write-Host 'Alguns servicos iniciam sob demanda e param sozinhos; prefira os ligados ao problema relatado.' -ForegroundColor DarkGray
            $Pick = Read-SDChoice -Prompt 'Qual servico iniciar? (0 para voltar)' -Max $Services.Count
            if ($Pick -eq 0) { return }
            $Target = $Services[$Pick - 1].Servico
        }
        'REINICIAR_DISPOSITIVO' {
            $Devices = @(Get-SDRepairableDevice)
            if ($Devices.Count -eq 0) {
                Write-Host 'Nenhum dispositivo com erro que o assistente possa reiniciar.' -ForegroundColor Green
                return
            }
            for ($Index = 0; $Index -lt $Devices.Count; $Index++) {
                Write-Host ('  [{0}] {1} (classe {2}, codigo {3})' -f ($Index + 1), (ConvertTo-SDPlainText $Devices[$Index].Dispositivo), $Devices[$Index].Classe, $Devices[$Index].Codigo)
            }
            $Pick = Read-SDChoice -Prompt 'Qual dispositivo reiniciar? (0 para voltar)' -Max $Devices.Count
            if ($Pick -eq 0) { return }
            $Target = $Devices[$Pick - 1].InstanceId
            if ($Devices[$Pick - 1].Classe -eq 'Net' -or $Devices[$Pick - 1].Classe -eq 'Display') {
                Write-Warning 'Reiniciar adaptador de rede ou de video pode derrubar o acesso remoto ou apagar a tela por instantes.'
            }
        }
        'RENOVAR_IP' {
            Write-Warning 'A conexao pode cair por alguns segundos. Em acesso remoto, a sessao pode ser encerrada.'
        }
        'RESET_REDE' {
            $Static = @(Get-SDStaticIpInterface)
            if ($Static.Count -gt 0) {
                Write-Warning ('Adaptadores com IP fixo: {0}. A redefinicao pode apagar essa configuracao; anote-a antes.' -f ($Static -join ', '))
            }
            Write-Warning 'Proxy, VPN e outras configuracoes manuais de rede podem precisar ser refeitas. O computador precisara reiniciar.'
        }
        'LIMPEZA_TEMP' {
            $Answer = ([string](Read-Host 'Esvaziar tambem a Lixeira? Os arquivos NAO poderao ser recuperados (s/N)')).Trim()
            $IncludeRecycleBin = ($Answer -eq 's' -or $Answer -eq 'S')
        }
        'REPARO_SISTEMA' {
            Write-Warning 'Pode levar de 15 a 60 minutos. Nao feche a janela nem desligue o computador.'
        }
    }

    Write-Host ''
    Write-Host 'SIMULACAO (nada sera alterado):' -ForegroundColor Cyan
    $Preview = Invoke-SDRepair -Id $Repair.Id -Target $Target -DataFolder $DataFolder -IncludeRecycleBin:$IncludeRecycleBin -WhatIf
    Write-Host ('Resultado da simulacao: {0}' -f (ConvertTo-SDPlainText $Preview.Detalhe)) -ForegroundColor DarkGray
    if ($Preview.Resultado -eq 'NADA A FAZER' -or $Preview.Resultado -eq 'FALHA') {
        return
    }

    Write-Host ''
    if (-not (Confirm-SDTyped -Prompt 'Digite SIM para executar o reparo (qualquer outra resposta cancela)')) {
        Write-Host 'Reparo cancelado. Nada foi alterado.'
        return
    }

    if ($Repair.PontoRestauracao) {
        Write-Host 'Criando ponto de restauracao...'
        $Point = Checkpoint-SDRestorePoint -Description ('Souzas Desk - antes de {0}' -f (ConvertTo-SDPlainText $Repair.Nome))
        Write-Host (ConvertTo-SDPlainText $Point.Detalhe)
        if (-not $Point.Criado) {
            Write-Warning 'Sem ponto de restauracao, nao sera possivel desfazer pelo Windows.'
            if (-not (Confirm-SDTyped -Prompt 'Digite SIM para continuar mesmo assim')) {
                Write-Host 'Reparo cancelado. Nada foi alterado.'
                return
            }
        }
    }

    $Result = Invoke-SDRepair -Id $Repair.Id -Target $Target -DataFolder $DataFolder -IncludeRecycleBin:$IncludeRecycleBin
    $Color = 'Green'
    if ($Result.Resultado -eq 'FALHA') { $Color = 'Red' }
    Write-Host ''
    Write-Host ('Resultado: {0} - {1}' -f $Result.Resultado, (ConvertTo-SDPlainText $Result.Detalhe)) -ForegroundColor $Color
    if ($Result.ReiniciarNecessario) {
        Write-Host 'Reinicie o computador para concluir o reparo.' -ForegroundColor Yellow
    }

    $Again = ([string](Read-Host 'Rodar o diagnostico de novo para conferir? (s/N)')).Trim()
    if ($Again -eq 's' -or $Again -eq 'S') {
        $After = Get-SDDiagnosticSummary -ShowProgress
        $Alerts = @($After.Alertas)
        Write-Host ('Pontos de atencao agora: {0} (antes: {1})' -f $Alerts.Count, @($Summary.Alertas).Count) -ForegroundColor Cyan
        foreach ($Alert in $Alerts) {
            Write-Host ('  - {0}' -f (ConvertTo-SDPlainText $Alert.Mensagem)) -ForegroundColor Yellow
        }
    }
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
        '14' {
            Invoke-SDMenuAction -ActionCode 'REPARO' -Action { Invoke-SDRepairAssistant }
            if ($script:ExitAfterAction) {
                return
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
