#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Consulta eventos criticos e de erro recentes do Windows (somente leitura).

.DESCRIPTION
    Le os logs System e Application com Get-WinEvent. Nao limpa nem
    exporta logs do Windows. As mensagens podem conter nomes de usuario
    ou de computador: elas aparecem so no console, nunca no relatorio.
#>

$script:LevelText = @{
    1 = 'Critico'
    2 = 'Erro'
    3 = 'Aviso'
}

$script:MaxMessageLength = 160

function ConvertTo-SDEventEntry {
    # Funcao interna (nao exportada): resume um EventLogRecord.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$EventRecord
    )

    $Level = [int]$EventRecord.Level
    $LevelName = 'Nivel {0}' -f $Level
    if ($script:LevelText.ContainsKey($Level)) {
        $LevelName = $script:LevelText[$Level]
    }

    # Primeira linha da mensagem, sem quebras e com tamanho limitado.
    $Message = [string]$EventRecord.Message
    if (-not [string]::IsNullOrWhiteSpace($Message)) {
        $Message = ($Message -split "`r?`n")[0].Trim()
        if ($Message.Length -gt $script:MaxMessageLength) {
            $Message = $Message.Substring(0, $script:MaxMessageLength) + '...'
        }
    }
    else {
        $Message = '(sem descricao)'
    }

    [pscustomobject][ordered]@{
        DataHora = ([datetime]$EventRecord.TimeCreated).ToString('yyyy-MM-dd HH:mm')
        Log      = [string]$EventRecord.LogName
        Nivel    = $LevelName
        Origem   = [string]$EventRecord.ProviderName
        Id       = [int]$EventRecord.Id
        Mensagem = $Message
    }
}

function Get-SDRecentEvent {
    <#
    .SYNOPSIS
        Lista eventos criticos e de erro dos ultimos dias.
    .PARAMETER Days
        Janela de tempo, em dias.
    .PARAMETER MaxEvents
        Maximo de eventos por log.
    .PARAMETER LogName
        Logs consultados.
    .EXAMPLE
        Get-SDRecentEvent -Days 3 | Format-Table
    #>
    [CmdletBinding()]
    param(
        [ValidateRange(1, 90)]
        [int]$Days = 7,

        [ValidateRange(1, 500)]
        [int]$MaxEvents = 50,

        [ValidateSet('System', 'Application')]
        [string[]]$LogName = @('System', 'Application')
    )

    $Start = (Get-Date).AddDays(-$Days)

    foreach ($Log in $LogName) {
        $Filter = @{
            LogName   = $Log
            Level     = @(1, 2)
            StartTime = $Start
        }

        $Records = @()
        try {
            $Records = @(Get-WinEvent -FilterHashtable $Filter -MaxEvents $MaxEvents -ErrorAction Stop)
        }
        catch {
            # Nenhum evento no periodo nao e erro de diagnostico.
            if (-not ([string]$_.FullyQualifiedErrorId).StartsWith(
                    'NoMatchingEventsFound', [StringComparison]::Ordinal)) {
                throw
            }
        }

        foreach ($Record in $Records) {
            ConvertTo-SDEventEntry -EventRecord $Record
        }
    }
}

function Get-SDEventSummary {
    <#
    .SYNOPSIS
        Agrupa eventos por origem e Id, sem mensagens (seguro para relatorios).
    .PARAMETER EventEntry
        Saida de Get-SDRecentEvent.
    .EXAMPLE
        Get-SDRecentEvent | Get-SDEventSummary
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline = $true)]
        [psobject[]]$EventEntry
    )

    begin {
        $All = New-Object System.Collections.ArrayList
    }
    process {
        foreach ($Entry in $EventEntry) {
            if ($null -ne $Entry) {
                [void]$All.Add($Entry)
            }
        }
    }
    end {
        $All |
            Group-Object -Property Log, Nivel, Origem, Id |
            Sort-Object -Property Count -Descending |
            ForEach-Object {
                $First = $_.Group[0]
                [pscustomobject][ordered]@{
                    Log         = $First.Log
                    Nivel       = $First.Nivel
                    Origem      = $First.Origem
                    Id          = $First.Id
                    Ocorrencias = $_.Count
                    UltimaVez   = ($_.Group | Sort-Object -Property DataHora -Descending | Select-Object -First 1).DataHora
                }
            }
    }
}

Export-ModuleMember -Function Get-SDRecentEvent, Get-SDEventSummary
