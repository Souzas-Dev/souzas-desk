#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Executa uma acao e registra o resultado.

.DESCRIPTION
    Separa erros do diagnostico de erros de auditoria.
    Permite substituir o gravador de log em testes.
#>

# Dependencia explicita: o gravador padrao usa Write-SDAuditEvent.
Import-Module -Name (Join-Path $PSScriptRoot 'Audit.psm1') -ErrorAction Stop

function Invoke-SDAction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        # Mantenha igual ao ValidateSet de Write-SDAuditEvent (Audit.psm1).
        [ValidateSet('SISTEMA', 'REDE', 'PING', 'RELATORIO', 'CONECTIVIDADE', 'DNS', 'SERVICOS',
            'IMPRESSORAS', 'DRIVERS', 'ARMAZENAMENTO', 'EVENTOS', 'RELATORIO_HTML', 'RELATORIO_EMPRESA', 'REPARO', 'TESTE')]
        [string]$ActionCode,

        [Parameter(Mandatory)]
        [scriptblock]$Action,

        [Parameter(Mandatory)]
        [string]$DataFolder,

        [scriptblock]$AuditWriter = {
            param($Code, $Status, $Folder)

            Write-SDAuditEvent -Action $Code `
                -Status $Status `
                -DataFolder $Folder `
                -ErrorAction Stop
        }
    )

    $Status = 'OK'

    # Etapa 1: executar o diagnostico
    try {
        & $Action
    }
    catch {
        $Status = 'ERRO'

        Write-Warning (
            'Falha ao executar {0}: {1}' -f `
            $ActionCode, $_.Exception.Message
        )
    }

    # Etapa 2: registrar o resultado separadamente
    try {
        & $AuditWriter $ActionCode $Status $DataFolder
    }
    catch {
        Write-Warning 'Nao foi possivel salvar o registro local.'
    }
}

Export-ModuleMember -Function Invoke-SDAction
