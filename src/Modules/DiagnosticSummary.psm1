#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Reune todos os diagnosticos em um resumo seguro para relatorios.

.DESCRIPTION
    Cada secao roda isolada: a falha de uma nao impede as demais e fica
    registrada em Erros. O resumo nao contem IP, gateway, DNS, MAC,
    nome do computador, usuario, nomes de impressora nem mensagens de
    eventos (que podem conter esses dados).
#>

# Dependencias explicitas: cada modulo tem seu proprio escopo.
foreach ($ModuleName in @('AppInfo', 'SystemInfo', 'NetworkInfo', 'StorageInfo',
        'ServiceInfo', 'PrinterInfo', 'DriverInfo', 'EventInfo')) {
    Import-Module -Name (Join-Path $PSScriptRoot ($ModuleName + '.psm1')) -ErrorAction Stop
}

# Acima disso (em horas) recomenda reiniciar.
$script:LongUptimeHours = 168

function Get-SDDiagnosticAlert {
    <#
    .SYNOPSIS
        Gera a lista de alertas a partir de um resumo (logica pura).
    .PARAMETER Summary
        Objeto retornado por Get-SDDiagnosticSummary.
    .EXAMPLE
        Get-SDDiagnosticAlert -Summary $Resumo
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Summary
    )

    $Alerts = New-Object System.Collections.ArrayList

    if ($null -ne $Summary.Sistema -and [double]$Summary.Sistema.HorasLigado -gt $script:LongUptimeHours) {
        [void]$Alerts.Add(('Computador ligado ha {0} horas sem reiniciar: recomenda-se reiniciar.' -f $Summary.Sistema.HorasLigado))
    }

    if ($null -ne $Summary.Conectividade -and
        -not ([string]$Summary.Conectividade.Conclusao).StartsWith('Conectividade OK', [StringComparison]::Ordinal)) {
        [void]$Alerts.Add(('Conectividade: {0}' -f $Summary.Conectividade.Conclusao))
    }

    foreach ($Volume in @($Summary.Volumes)) {
        if ($null -ne $Volume -and $Volume.Situacao -ne 'OK') {
            [void]$Alerts.Add(('Unidade {0} com {1}% livre ({2} GB).' -f $Volume.Unidade, $Volume.PercentLivre, $Volume.LivreGB))
        }
    }

    foreach ($Disk in @($Summary.Discos)) {
        if ($null -ne $Disk -and -not [string]::IsNullOrWhiteSpace($Disk.Saude) -and $Disk.Saude -ne 'Healthy') {
            [void]$Alerts.Add(('Disco {0} com saude {1}: faca backup e avalie a troca.' -f $Disk.Disco, $Disk.Saude))
        }
    }

    foreach ($Service in @($Summary.Servicos)) {
        if ($null -ne $Service -and $Service.Situacao -eq 'ATENCAO') {
            [void]$Alerts.Add(('Servico {0} ({1}) automatico e parado.' -f $Service.Descricao, $Service.Servico))
        }
    }

    if ($null -ne $Summary.Impressoras -and [int]$Summary.Impressoras.Offline -gt 0) {
        [void]$Alerts.Add(('{0} impressora(s) offline.' -f $Summary.Impressoras.Offline))
    }
    if ($null -ne $Summary.Impressoras -and [int]$Summary.Impressoras.ComFilaParada -gt 0) {
        [void]$Alerts.Add(('{0} impressora(s) com trabalhos parados na fila.' -f $Summary.Impressoras.ComFilaParada))
    }

    $Problems = @($Summary.DispositivosComProblema | Where-Object { $null -ne $_ })
    if ($Problems.Count -gt 0) {
        [void]$Alerts.Add(('{0} dispositivo(s) com problema no Gerenciador de Dispositivos.' -f $Problems.Count))
    }

    if ($null -ne $Summary.Drivers -and [int]$Summary.Drivers.SemAssinatura -gt 0) {
        [void]$Alerts.Add(('{0} driver(s) sem assinatura digital.' -f $Summary.Drivers.SemAssinatura))
    }

    $Critical = @($Summary.Eventos | Where-Object { $null -ne $_ -and $_.Nivel -eq 'Critico' })
    if ($Critical.Count -gt 0) {
        $Total = ($Critical | Measure-Object -Property Ocorrencias -Sum).Sum
        [void]$Alerts.Add(('{0} evento(s) critico(s) nos ultimos {1} dias.' -f $Total, $Summary.DiasEventos))
    }

    foreach ($Failure in @($Summary.Erros)) {
        if ($null -ne $Failure) {
            [void]$Alerts.Add(('Secao "{0}" nao pode ser consultada.' -f $Failure.Secao))
        }
    }

    return [string[]]@($Alerts)
}

function Get-SDDiagnosticSummary {
    <#
    .SYNOPSIS
        Executa todos os diagnosticos de leitura e retorna um resumo sem dados pessoais.
    .PARAMETER EventDays
        Janela de eventos, em dias.
    .PARAMETER SkipConnectivity
        Nao executa o diagnostico de conectividade em etapas.
    .PARAMETER ShowProgress
        Exibe a barra de progresso.
    .EXAMPLE
        Get-SDDiagnosticSummary
    #>
    [CmdletBinding()]
    param(
        [ValidateRange(1, 90)]
        [int]$EventDays = 7,

        [switch]$SkipConnectivity,

        [switch]$ShowProgress
    )

    $Errors = New-Object System.Collections.ArrayList
    $Sections = @('Sistema', 'Conectividade', 'Armazenamento', 'Servicos',
        'Impressoras', 'Dispositivos', 'Drivers', 'Eventos')
    $State = @{ Index = 0 }

    $Invoke = {
        param([string]$Name, [scriptblock]$Block)

        $State.Index++
        if ($ShowProgress) {
            Write-Progress -Activity 'Souzas Desk - diagnostico completo' -Status $Name `
                -PercentComplete ([int](($State.Index / $Sections.Count) * 100))
        }
        try {
            return (& $Block)
        }
        catch {
            [void]$Errors.Add([pscustomobject][ordered]@{
                    Secao = $Name
                    Erro  = $_.Exception.Message
                })
            return $null
        }
    }

    $System = & $Invoke 'Sistema' { Get-SDSystemInfo }

    $Connectivity = $null
    if ($SkipConnectivity) {
        $State.Index++
    }
    else {
        $Connectivity = & $Invoke 'Conectividade' {
            $Check = Invoke-SDConnectivityCheck
            [pscustomobject][ordered]@{
                Etapas    = @($Check.Etapas | ForEach-Object {
                        [pscustomobject][ordered]@{ Etapa = $_.Etapa; Resultado = $_.Resultado }
                    })
                Conclusao = $Check.Conclusao
            }
        }
    }

    $Volumes = & $Invoke 'Armazenamento' { @(Get-SDStorageInfo) }
    $Disks = @()
    try {
        $Disks = @(Get-SDDiskHealth | Select-Object -Property Disco, Tipo, TamanhoGB, Saude)
    }
    catch {
        # Saude do disco e opcional: em alguns ambientes exige permissao extra.
        $Disks = @()
    }

    $Services = & $Invoke 'Servicos' {
        $Key = @(Get-SDServiceStatus)
        $Stopped = @(Get-SDServiceStatus -AutomaticStopped)
        [pscustomobject]@{ Key = $Key; StoppedCount = $Stopped.Count }
    }

    $Printers = & $Invoke 'Impressoras' {
        $List = @(Get-SDPrinterInfo)
        [pscustomobject][ordered]@{
            Total         = $List.Count
            Offline       = @($List | Where-Object { $_.Situacao -eq 'OFFLINE' }).Count
            ComFilaParada = @($List | Where-Object { $_.Situacao -eq 'FILA PARADA?' }).Count
            TemPadrao     = (@($List | Where-Object { $_.Padrao }).Count -gt 0)
        }
    }

    $Devices = & $Invoke 'Dispositivos' { @(Get-SDDeviceProblem) }

    $Drivers = & $Invoke 'Drivers' {
        $Driver = Get-SDDriverSummary -OldestCount 0
        [pscustomobject][ordered]@{
            Total         = $Driver.TotalDrivers
            SemAssinatura = $Driver.SemAssinatura
        }
    }

    $Events = & $Invoke 'Eventos' { @(Get-SDRecentEvent -Days $EventDays | Get-SDEventSummary) }

    if ($ShowProgress) {
        Write-Progress -Activity 'Souzas Desk - diagnostico completo' -Completed
    }

    $KeyServices = @()
    $StoppedCount = $null
    if ($null -ne $Services) {
        $KeyServices = @($Services.Key)
        $StoppedCount = $Services.StoppedCount
    }

    $Summary = [pscustomobject][ordered]@{
        Projeto                  = 'Souzas Desk'
        Versao                   = Get-SDVersion
        GeradoEm                 = (Get-Date).ToString('o')
        Sistema                  = $System
        Conectividade            = $Connectivity
        Volumes                  = @($Volumes)
        Discos                   = @($Disks)
        Servicos                 = $KeyServices
        ServicosAutoParados      = $StoppedCount
        Impressoras              = $Printers
        DispositivosComProblema  = @($Devices)
        Drivers                  = $Drivers
        DiasEventos              = $EventDays
        Eventos                  = @($Events)
        Erros                    = @($Errors)
        Alertas                  = @()
    }

    $Summary.Alertas = @(Get-SDDiagnosticAlert -Summary $Summary)
    return $Summary
}

Export-ModuleMember -Function Get-SDDiagnosticSummary, Get-SDDiagnosticAlert
