#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Extrai do CHANGELOG as notas de uma versao para a release do GitHub.
.DESCRIPTION
    Localiza o cabecalho "## [X.Y.Z]" por comparacao literal, copia o
    conteudo ate a proxima versao e acrescenta as secoes fixas de
    verificacao do download e de licenciamento.
    Retorna as linhas das notas; nao grava arquivos.
.PARAMETER Version
    Versao no formato X.Y.Z, sem o prefixo "v".
.PARAMETER ChangelogPath
    Caminho do CHANGELOG. Padrao: CHANGELOG.md na raiz do repositorio.
.EXAMPLE
    .\build\Get-SDReleaseNotes.ps1 -Version 0.1.2
#>
[CmdletBinding()]
[OutputType([string[]])]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [string]$ChangelogPath
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($ChangelogPath)) {
    $ChangelogPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'CHANGELOG.md'
}

$Lines = @(Get-Content -LiteralPath $ChangelogPath -Encoding UTF8)

# Comparacao literal e ordinal. Com -like, "[0.1.2]" seria um curinga de
# conjunto de caracteres e o cabecalho nunca seria encontrado (Issue #24).
# O "]" no fim do cabecalho impede que 0.1.2 case com 0.1.20.
$Header = '## [{0}]' -f $Version
$Start = -1
for ($i = 0; $i -lt $Lines.Count; $i++) {
    if ($Lines[$i].StartsWith($Header, [StringComparison]::Ordinal)) {
        $Start = $i + 1
        break
    }
}
if ($Start -lt 0) {
    throw "CHANGELOG sem entrada para $Version."
}

$Notes = New-Object System.Collections.Generic.List[string]
for ($i = $Start; $i -lt $Lines.Count; $i++) {
    if ($Lines[$i].StartsWith('## [', [StringComparison]::Ordinal)) { break }
    if ($Lines[$i] -eq '---') { continue }
    $Notes.Add($Lines[$i])
}

$Preenchidas = @($Notes | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
if ($Preenchidas.Count -eq 0) {
    throw "Entrada $Version do CHANGELOG esta vazia."
}

$Notes.Add('')
$Notes.Add('### Verificacao do download')
$Notes.Add('')
$Notes.Add('Compare o SHA256 do zip com o arquivo `.sha256` publicado e desbloqueie os arquivos antes de executar. Instrucoes no README.')
$Notes.Add('')
$Notes.Add('### Licenciamento')
$Notes.Add('')
$Notes.Add('Licenciado sob a GNU GPLv3 (GPL-3.0-only) com termos adicionais da Secao 7: obras derivadas com interface interativa devem preservar a atribuicao By Souzas Dev nos avisos legais exibidos. Uso comercial, modificacao e redistribuicao sao permitidos nessas condicoes. Veja LICENSE e NOTICE no pacote.')
$Notes.Add('')
$Notes.Add('Projeto original: Souzas Dev.')

$Notes.ToArray()
