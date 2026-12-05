# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Registra somente o codigo da acao, status e horario (sem dados de usuario/rede).
.DESCRIPTION
    Quando acoes.csv passa de MaxLogBytes, ele e arquivado como
    acoes-AAAAMMDD-HHMMSS.csv e um novo arquivo e iniciado. Os arquivados
    antigos sao removidos por Clear-SDOldData.
#>

# Tamanho maximo de acoes.csv antes da rotacao.
$script:MaxLogBytes = 1MB

function Write-SDAuditEvent {
    [CmdletBinding()]
    param(
        # Mantenha igual ao ValidateSet de Invoke-SDAction (MenuAction.psm1).
        [Parameter(Mandatory = $true)]
        [ValidateSet('SISTEMA', 'REDE', 'PING', 'RELATORIO', 'CONECTIVIDADE', 'DNS', 'SERVICOS',
            'IMPRESSORAS', 'DRIVERS', 'ARMAZENAMENTO', 'EVENTOS', 'RELATORIO_HTML', 'RELATORIO_EMPRESA', 'REPARO', 'TESTE')]
        [string] $Action,
        [Parameter(Mandatory = $true)][ValidateSet('OK', 'ERRO')][string] $Status,
        [Parameter(Mandatory = $true)][string] $DataFolder
    )

    $LogFolder = Join-Path $DataFolder 'logs'
    if (-not (Test-Path -LiteralPath $LogFolder -PathType Container)) {
        New-Item -Path $LogFolder -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }

    $File = Join-Path $LogFolder 'acoes.csv'

    # Rotacao: arquiva o log atual quando ele fica grande demais.
    $Current = Get-Item -LiteralPath $File -ErrorAction SilentlyContinue
    if ($null -ne $Current -and $Current.Length -ge $script:MaxLogBytes) {
        $Archive = Join-Path $LogFolder ('acoes-{0}.csv' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
        if (-not (Test-Path -LiteralPath $Archive)) {
            Move-Item -LiteralPath $File -Destination $Archive -ErrorAction Stop
        }
    }

    if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
        Set-Content -LiteralPath $File -Value 'DataHora,Acao,Status' -Encoding UTF8 -ErrorAction Stop
    }

    $Timestamp = (Get-Date).ToString('o')
    Add-Content -LiteralPath $File -Value ('{0},{1},{2}' -f $Timestamp, $Action, $Status) -Encoding UTF8 -ErrorAction Stop
}

Export-ModuleMember -Function Write-SDAuditEvent
