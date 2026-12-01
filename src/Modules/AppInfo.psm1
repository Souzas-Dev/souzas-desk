#Requires -Version 5.1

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

Export-ModuleMember -Function Get-SDVersion, Get-SDDefaultDataFolder
