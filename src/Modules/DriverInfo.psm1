#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Inventario de drivers e dispositivos com problema (somente leitura).

.DESCRIPTION
    Usa Win32_PnPEntity (codigo de erro do Gerenciador de Dispositivos)
    e Win32_PnPSignedDriver (inventario). Nao instala nem remove drivers.
#>

# Codigos mais comuns do Gerenciador de Dispositivos (ConfigManagerErrorCode).
# Textos com acentos (vao para o HTML); o menu os converte com ConvertTo-SDPlainText.
$script:DeviceErrorText = @{
    1  = 'Configuração incorreta'
    3  = 'Driver corrompido ou sem memória'
    10 = 'Dispositivo não pode iniciar'
    12 = 'Recursos insuficientes'
    14 = 'Requer reinicialização'
    18 = 'Driver precisa ser reinstalado'
    19 = 'Registro de configuração corrompido'
    21 = 'Windows removendo o dispositivo'
    22 = 'Dispositivo desativado'
    24 = 'Dispositivo ausente ou sem driver'
    28 = 'Driver não instalado'
    31 = 'Dispositivo não funciona corretamente'
    32 = 'Serviço do driver desativado'
    37 = 'Falha na inicialização do driver'
    39 = 'Driver ausente ou corrompido'
    41 = 'Driver carregado, mas hardware não encontrado'
    43 = 'Dispositivo relatou problema'
    48 = 'Driver bloqueado por incompatibilidade'
    52 = 'Assinatura digital do driver não verificada'
}

# 45 = dispositivo nao conectado no momento (nao e problema).
$script:IgnoredDeviceErrors = @(0, 45)

function ConvertTo-SDDeviceProblem {
    # Funcao interna (nao exportada): descreve um Win32_PnPEntity com erro.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Device
    )

    $Code = [int]$Device.ConfigManagerErrorCode
    $Text = 'Código {0}' -f $Code
    if ($script:DeviceErrorText.ContainsKey($Code)) {
        $Text = $script:DeviceErrorText[$Code]
    }

    $Name = [string]$Device.Name
    if ([string]::IsNullOrWhiteSpace($Name)) {
        $Name = '(sem nome)'
    }

    [pscustomobject][ordered]@{
        Dispositivo = $Name
        Classe      = [string]$Device.PNPClass
        Codigo      = $Code
        Problema    = $Text
    }
}

function Get-SDDeviceProblem {
    <#
    .SYNOPSIS
        Lista dispositivos com erro no Gerenciador de Dispositivos.
    .OUTPUTS
        PSCustomObject (Dispositivo, Classe, Codigo, Problema)
    .EXAMPLE
        Get-SDDeviceProblem | Format-Table
    #>
    [CmdletBinding()]
    param()

    $Devices = @(Get-CimInstance -ClassName Win32_PnPEntity `
            -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)

    foreach ($Device in $Devices) {
        if ($script:IgnoredDeviceErrors -notcontains [int]$Device.ConfigManagerErrorCode) {
            ConvertTo-SDDeviceProblem -Device $Device
        }
    }
}

function Get-SDDriverSummary {
    <#
    .SYNOPSIS
        Resume o inventario de drivers: total, sem assinatura e os mais antigos.
    .DESCRIPTION
        A consulta a Win32_PnPSignedDriver pode levar alguns segundos.
    .PARAMETER OldestCount
        Quantos drivers mais antigos listar.
    .EXAMPLE
        Get-SDDriverSummary
    #>
    [CmdletBinding()]
    param(
        [ValidateRange(0, 50)]
        [int]$OldestCount = 5
    )

    $Drivers = @(Get-CimInstance -ClassName Win32_PnPSignedDriver -ErrorAction Stop |
            Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_.DeviceName) })

    $Unsigned = @($Drivers | Where-Object { $_.IsSigned -eq $false })

    $Oldest = @($Drivers |
            Where-Object { $null -ne $_.DriverDate } |
            Sort-Object -Property DriverDate |
            Select-Object -First $OldestCount |
            ForEach-Object {
                [pscustomobject][ordered]@{
                    Dispositivo = [string]$_.DeviceName
                    Fabricante  = [string]$_.Manufacturer
                    Versao      = [string]$_.DriverVersion
                    Data        = ([datetime]$_.DriverDate).ToString('yyyy-MM-dd')
                }
            })

    [pscustomobject][ordered]@{
        TotalDrivers   = $Drivers.Count
        SemAssinatura  = $Unsigned.Count
        ListaSemAssinatura = @($Unsigned | ForEach-Object { [string]$_.DeviceName })
        MaisAntigos    = $Oldest
    }
}

Export-ModuleMember -Function Get-SDDeviceProblem, Get-SDDriverSummary
