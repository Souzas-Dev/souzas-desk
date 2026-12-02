#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Informacoes da aplicacao: versao e pasta de dados.

.DESCRIPTION
    A versao e lida do manifesto src\SouzasDesk.psd1, fonte unica
    de versionamento do projeto.
#>

$script:ManifestPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'SouzasDesk.psd1'

function Get-SDVersion {
    <#
    .SYNOPSIS
        Retorna a versao do Souzas Desk definida no manifesto.
    .OUTPUTS
        System.String
    .EXAMPLE
        Get-SDVersion
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $Manifest = Import-PowerShellDataFile -LiteralPath $script:ManifestPath -ErrorAction Stop
    return [string]$Manifest.ModuleVersion
}

function Get-SDDefaultDataFolder {
    <#
    .SYNOPSIS
        Retorna a pasta padrao de relatorios e logs.
    .DESCRIPTION
        Usa %LOCALAPPDATA%\SouzasDesk, gravavel por usuario comum
        e separada da pasta do codigo.
    .OUTPUTS
        System.String
    .EXAMPLE
        Get-SDDefaultDataFolder
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        throw 'Variavel LOCALAPPDATA indisponivel; informe -DataFolder.'
    }

    return (Join-Path $env:LOCALAPPDATA 'SouzasDesk')
}

function Get-SDLegalNotice {
    <#
    .SYNOPSIS
        Retorna os avisos legais exibidos pela interface do Souzas Desk.
    .DESCRIPTION
        Atende a Secao 5(d) da GNU GPLv3 (Avisos Legais Apropriados):
        autoria, ausencia de garantia e onde consultar a licenca.
        A atribuicao By Souzas Dev deve ser preservada em obras
        derivadas, conforme o termo adicional da Secao 7(b) no NOTICE.
    .OUTPUTS
        System.String[]
    .EXAMPLE
        Get-SDLegalNotice
    #>
    [CmdletBinding()]
    [OutputType([string[]])]
    param()

    return @(
        'By Souzas Dev | Copyright (C) 2026 Eduardo Souza',
        'Software livre sob a GNU GPLv3 com termos adicionais.',
        'SEM QUALQUER GARANTIA. Veja os arquivos LICENSE e NOTICE.'
    )
}

Export-ModuleMember -Function Get-SDVersion, Get-SDDefaultDataFolder, Get-SDLegalNotice
