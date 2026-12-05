#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Consulta servicos do Windows importantes para suporte (somente leitura).

.DESCRIPTION
    Nao inicia, para nem altera servicos. Usa Win32_Service, que traz o
    tipo de inicializacao (StartMode) tambem no Windows PowerShell 5.1.
#>

# Servicos que costumam explicar problemas comuns de suporte.
$script:KeyServices = [ordered]@{
    'Winmgmt'           = 'Instrumentacao (WMI)'
    'EventLog'          = 'Log de eventos'
    'Dhcp'              = 'Cliente DHCP'
    'Dnscache'          = 'Cliente DNS'
    'LanmanWorkstation' = 'Estacao de trabalho (rede/SMB)'
    'NlaSvc'            = 'Reconhecimento de local de rede'
    'mpssvc'            = 'Firewall do Windows'
    'WinDefend'         = 'Antivirus Microsoft Defender'
    'Spooler'           = 'Spooler de impressao'
    'wuauserv'          = 'Windows Update'
    'BITS'              = 'Transferencia inteligente (BITS)'
    'W32Time'           = 'Horario do Windows'
    'AudioSrv'          = 'Audio do Windows'
}

function ConvertTo-SDServiceStatus {
    # Funcao interna (nao exportada): classifica um Win32_Service.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Service,

        [string]$Description
    )

    $Situacao = 'OK'
    if ([string]$Service.StartMode -eq 'Auto' -and [string]$Service.State -ne 'Running') {
        $Situacao = 'ATENCAO'
    }
    elseif ([string]$Service.StartMode -eq 'Disabled') {
        $Situacao = 'DESATIVADO'
    }

    if ([string]::IsNullOrWhiteSpace($Description)) {
        $Description = [string]$Service.DisplayName
    }

    [pscustomobject][ordered]@{
        Servico    = [string]$Service.Name
        Descricao  = $Description
        Estado     = [string]$Service.State
        Inicio     = [string]$Service.StartMode
        Situacao   = $Situacao
    }
}

function Get-SDServiceStatus {
    <#
    .SYNOPSIS
        Mostra o estado dos servicos-chave do Windows.
    .DESCRIPTION
        Com -AutomaticStopped, lista todos os servicos automaticos que
        estao parados. Alguns iniciam por gatilho e param sozinhos, entao
        o resultado e um indicio, nao um defeito confirmado.
    .PARAMETER AutomaticStopped
        Lista servicos automaticos parados em vez dos servicos-chave.
    .EXAMPLE
        Get-SDServiceStatus | Format-Table
    .EXAMPLE
        Get-SDServiceStatus -AutomaticStopped
    #>
    [CmdletBinding()]
    param(
        [switch]$AutomaticStopped
    )

    if ($AutomaticStopped) {
        $Services = @(Get-CimInstance -ClassName Win32_Service `
                -Filter "StartMode = 'Auto' AND State <> 'Running'" -ErrorAction Stop)
        foreach ($Service in ($Services | Sort-Object -Property Name)) {
            ConvertTo-SDServiceStatus -Service $Service
        }
        return
    }

    $All = @{}
    foreach ($Service in @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop)) {
        $All[[string]$Service.Name] = $Service
    }

    foreach ($Name in $script:KeyServices.Keys) {
        if ($All.ContainsKey($Name)) {
            ConvertTo-SDServiceStatus -Service $All[$Name] -Description $script:KeyServices[$Name]
        }
        else {
            [pscustomobject][ordered]@{
                Servico   = $Name
                Descricao = $script:KeyServices[$Name]
                Estado    = 'Nao encontrado'
                Inicio    = '-'
                Situacao  = 'AUSENTE'
            }
        }
    }
}

Export-ModuleMember -Function Get-SDServiceStatus
