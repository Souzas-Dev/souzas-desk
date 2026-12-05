#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Diagnostico de impressoras (somente leitura).

.DESCRIPTION
    Usa Win32_Printer e Win32_PrintJob, disponiveis sem o modulo
    PrintManagement e sem privilegio de administrador. Nao cancela
    trabalhos nem reinicia o spooler.
#>

$script:PrinterStatusText = @{
    1 = 'Outro'
    2 = 'Desconhecido'
    3 = 'Ociosa'
    4 = 'Imprimindo'
    5 = 'Aquecendo'
    6 = 'Parada'
    7 = 'Offline'
}

function ConvertTo-SDPrinterStatus {
    # Funcao interna (nao exportada): classifica um Win32_Printer.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Printer,

        [int]$QueuedJobs = 0
    )

    $Code = [int]$Printer.PrinterStatus
    $Text = 'Desconhecido'
    if ($script:PrinterStatusText.ContainsKey($Code)) {
        $Text = $script:PrinterStatusText[$Code]
    }

    $Situacao = 'OK'
    if ([bool]$Printer.WorkOffline -or $Code -eq 7) {
        $Situacao = 'OFFLINE'
        $Text = 'Offline'
    }
    elseif ($Code -eq 6) {
        $Situacao = 'ATENCAO'
    }
    elseif ($QueuedJobs -gt 0 -and $Code -ne 4) {
        $Situacao = 'FILA PARADA?'
    }

    [pscustomobject][ordered]@{
        Impressora = [string]$Printer.Name
        Padrao     = [bool]$Printer.Default
        Rede       = [bool]$Printer.Network
        Estado     = $Text
        NaFila     = $QueuedJobs
        Situacao   = $Situacao
    }
}

function Get-SDPrinterInfo {
    <#
    .SYNOPSIS
        Lista impressoras instaladas, estado, fila e alertas.
    .OUTPUTS
        PSCustomObject (Impressora, Padrao, Rede, Estado, NaFila, Situacao)
    .EXAMPLE
        Get-SDPrinterInfo | Format-Table
    #>
    [CmdletBinding()]
    param()

    $Printers = @(Get-CimInstance -ClassName Win32_Printer -ErrorAction Stop)
    $Jobs = @(Get-CimInstance -ClassName Win32_PrintJob -ErrorAction SilentlyContinue)

    foreach ($Printer in $Printers) {
        # Win32_PrintJob.Name tem o formato "Impressora, IdDoTrabalho".
        $Prefix = ([string]$Printer.Name) + ','
        $Queued = @($Jobs | Where-Object {
                ([string]$_.Name).StartsWith($Prefix, [StringComparison]::OrdinalIgnoreCase)
            }).Count

        ConvertTo-SDPrinterStatus -Printer $Printer -QueuedJobs $Queued
    }
}

Export-ModuleMember -Function Get-SDPrinterInfo
