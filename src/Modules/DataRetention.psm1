#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Retencao dos dados do proprio Souzas Desk (relatorios e logs antigos).

.DESCRIPTION
    Apaga somente arquivos criados pelo Souzas Desk, identificados pelo nome,
    dentro das subpastas reports e logs da pasta de dados. Nao toca em
    nenhum outro arquivo nem no Windows. Suporta -WhatIf.
#>

# Padroes dos arquivos gerados pelo Souzas Desk.
$script:ReportPattern = '^((relatorio|diagnostico)-\d{8}-\d{6}-\d{3}\.(json|html)|empresa-[a-z0-9-]+-\d{8}-\d{6}-\d{3}\.html)$'
$script:ArchivedLogPattern = '^(acoes|reparos)-\d{8}-\d{6}\.csv$'

function Clear-SDOldData {
    <#
    .SYNOPSIS
        Remove relatorios e logs arquivados mais antigos que o periodo de retencao.
    .PARAMETER DataFolder
        Pasta de dados do Souzas Desk.
    .PARAMETER RetentionDays
        Idade minima (em dias) para remover. 0 desativa a limpeza.
    .OUTPUTS
        System.Int32 (quantidade de arquivos removidos)
    .EXAMPLE
        Clear-SDOldData -DataFolder (Get-SDDefaultDataFolder) -RetentionDays 90 -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    [OutputType([int])]
    param(
        [Parameter(Mandatory = $true)]
        [string]$DataFolder,

        [ValidateRange(0, 3650)]
        [int]$RetentionDays = 90
    )

    if ($RetentionDays -eq 0) {
        return 0
    }

    $Limit = (Get-Date).AddDays(-$RetentionDays)
    $Removed = 0

    $Targets = @(
        @{ Folder = (Join-Path $DataFolder 'reports'); Pattern = $script:ReportPattern },
        @{ Folder = (Join-Path $DataFolder 'logs'); Pattern = $script:ArchivedLogPattern }
    )

    foreach ($Target in $Targets) {
        if (-not (Test-Path -LiteralPath $Target.Folder -PathType Container)) {
            continue
        }

        $Files = @(Get-ChildItem -LiteralPath $Target.Folder -File -ErrorAction Stop |
                Where-Object { $_.Name -match $Target.Pattern -and $_.LastWriteTime -lt $Limit })

        foreach ($File in $Files) {
            if ($PSCmdlet.ShouldProcess($File.FullName, 'Remover arquivo antigo do Souzas Desk')) {
                Remove-Item -LiteralPath $File.FullName -Force -ErrorAction Stop
                $Removed++
            }
        }
    }

    return $Removed
}

Export-ModuleMember -Function Clear-SDOldData
