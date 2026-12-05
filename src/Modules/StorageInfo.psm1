#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Informacoes de armazenamento: espaco livre por volume e saude dos discos.

.DESCRIPTION
    Somente leitura. Usa Win32_LogicalDisk (discos locais) e, quando
    disponivel, Get-PhysicalDisk (modulo Storage) para o estado de saude.
#>

# Abaixo deste percentual de espaco livre o volume recebe alerta.
$script:LowSpacePercent = 10

function ConvertTo-SDVolumeStatus {
    # Funcao interna (nao exportada): converte um Win32_LogicalDisk em objeto de saida.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Disk
    )

    $SizeGB = [math]::Round([double]$Disk.Size / 1GB, 1)
    $FreeGB = [math]::Round([double]$Disk.FreeSpace / 1GB, 1)
    $FreePercent = 0
    if ([double]$Disk.Size -gt 0) {
        $FreePercent = [math]::Round(([double]$Disk.FreeSpace / [double]$Disk.Size) * 100, 1)
    }

    $Alert = 'OK'
    if ($FreePercent -lt $script:LowSpacePercent) {
        $Alert = 'POUCO ESPACO'
    }

    [pscustomobject][ordered]@{
        Unidade        = [string]$Disk.DeviceID
        SistemaArquivo = [string]$Disk.FileSystem
        TotalGB        = $SizeGB
        LivreGB        = $FreeGB
        PercentLivre   = $FreePercent
        Situacao       = $Alert
    }
}

function Get-SDStorageInfo {
    <#
    .SYNOPSIS
        Lista os volumes locais com espaco total, livre e alerta de pouco espaco.
    .OUTPUTS
        PSCustomObject (Unidade, SistemaArquivo, TotalGB, LivreGB, PercentLivre, Situacao)
    .EXAMPLE
        Get-SDStorageInfo | Format-Table
    #>
    [CmdletBinding()]
    param()

    # DriveType 3 = disco local fixo.
    $Disks = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType = 3' -ErrorAction Stop)
    foreach ($Disk in $Disks) {
        ConvertTo-SDVolumeStatus -Disk $Disk
    }
}

function Get-SDDiskHealth {
    <#
    .SYNOPSIS
        Retorna o estado de saude dos discos fisicos informado pelo Windows.
    .DESCRIPTION
        Usa Get-PhysicalDisk. Se o modulo Storage nao estiver disponivel,
        nao retorna nada (nao e falha do diagnostico).
    .EXAMPLE
        Get-SDDiskHealth | Format-Table
    #>
    [CmdletBinding()]
    param()

    if (-not (Get-Command -Name Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        return
    }

    foreach ($Disk in @(Get-PhysicalDisk -ErrorAction Stop)) {
        [pscustomobject][ordered]@{
            Disco       = [string]$Disk.FriendlyName
            Tipo        = [string]$Disk.MediaType
            TamanhoGB   = [math]::Round([double]$Disk.Size / 1GB, 1)
            Saude       = [string]$Disk.HealthStatus
            Operacional = (@($Disk.OperationalStatus) -join ', ')
        }
    }
}

Export-ModuleMember -Function Get-SDStorageInfo, Get-SDDiskHealth
