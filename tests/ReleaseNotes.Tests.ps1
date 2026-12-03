#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
<#
.SYNOPSIS
    Garante que as notas da release sao extraidas corretamente do CHANGELOG.
.DESCRIPTION
    Exercita build\Get-SDReleaseNotes.ps1 em todo PR, para que a logica
    usada pelo workflow de release nao seja testada pela primeira vez no
    envio de uma tag (Issue #24). Grava apenas em pasta temporaria.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$NotesScript = Join-Path $Root 'build\Get-SDReleaseNotes.ps1'
$Falhas = @()

$Temp = Join-Path ([System.IO.Path]::GetTempPath()) ('sd-releasenotes-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp -Force | Out-Null
$Utf8 = New-Object System.Text.UTF8Encoding($true)

function Write-TestChangelog {
    param([string]$Name, [string[]]$Content)
    $Path = Join-Path $Temp $Name
    [System.IO.File]::WriteAllLines($Path, $Content, $Utf8)
    return $Path
}

function Test-Failure {
    param([scriptblock]$Action)
    try {
        & $Action | Out-Null
        return $false
    }
    catch {
        return $true
    }
}

try {
    Write-Host '[1/8] Extraindo as notas da versao atual do manifesto...'
    $Manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $Root 'src\SouzasDesk.psd1')
    $Version = [string]$Manifest.ModuleVersion
    try {
        $Notas = @(& $NotesScript -Version $Version)
        if (@($Notas | Where-Object { $_.StartsWith('## [', [StringComparison]::Ordinal) }).Count -gt 0) {
            $Falhas += 'As notas incluem um cabecalho de versao.'
        }
        if ($Notas -notcontains 'Projeto original: Souzas Dev.') {
            $Falhas += 'As notas nao terminam com a autoria do projeto.'
        }
        $Atestado = 'gh attestation verify SouzasDesk-v{0}.zip --repo Souzas-Dev/souzas-desk' -f $Version
        if (@($Notas | Where-Object { $_.Contains($Atestado) }).Count -ne 1) {
            $Falhas += 'As notas nao ensinam a verificar o atestado de procedencia do zip da versao.'
        }
        if ($Notas.Count -eq 0 -or [string]::IsNullOrWhiteSpace($Notas[0])) {
            $Falhas += 'As notas reais comecam com linha em branco.'
        }
    }
    catch {
        $Falhas += ('CHANGELOG real sem notas para {0}: {1}' -f $Version, $_.Exception.Message)
    }

    Write-Host '[2/8] Regressao: colchetes do cabecalho nao sao curinga...'
    $Changelog = Write-TestChangelog -Name 'regressao.md' -Content @(
        '# Historico', '',
        '## [1.2.3] - 2026-01-01', '',
        '### Adicionado', '',
        '- item novo', '',
        '---', '',
        '## [1.2.2] - 2025-12-01', '',
        '- item antigo'
    )
    $Notas = @(& $NotesScript -Version '1.2.3' -ChangelogPath $Changelog)
    if ($Notas -notcontains '- item novo') {
        $Falhas += 'Entrada 1.2.3 nao foi extraida.'
    }
    if ($Notas -contains '- item antigo') {
        $Falhas += 'As notas avancaram sobre a versao seguinte.'
    }
    if ($Notas -contains '---') {
        $Falhas += 'O separador --- nao foi removido.'
    }

    Write-Host '[3/8] Versao parecida nao e confundida (1.2.3 x 1.2.30)...'
    $Changelog = Write-TestChangelog -Name 'parecida.md' -Content @(
        '## [1.2.30] - 2026-01-01', '', '- item da 1.2.30'
    )
    if (-not (Test-Failure { & $NotesScript -Version '1.2.3' -ChangelogPath $Changelog })) {
        $Falhas += 'A versao 1.2.3 casou com o cabecalho da 1.2.30.'
    }

    Write-Host '[4/8] Versao ausente falha...'
    if (-not (Test-Failure { & $NotesScript -Version '9.9.9' -ChangelogPath $Changelog })) {
        $Falhas += 'Versao ausente no CHANGELOG nao gerou erro.'
    }

    Write-Host '[5/8] Entrada vazia falha...'
    $Changelog = Write-TestChangelog -Name 'vazia.md' -Content @(
        '## [2.0.0] - 2026-01-01', '', '---', '',
        '## [1.0.0] - 2025-01-01', '', '- item'
    )
    if (-not (Test-Failure { & $NotesScript -Version '2.0.0' -ChangelogPath $Changelog })) {
        $Falhas += 'Entrada vazia no CHANGELOG nao gerou erro.'
    }

    Write-Host '[6/8] Linhas em branco: sem sobra no inicio, no fim ou repetidas...'
    $Changelog = Write-TestChangelog -Name 'brancos.md' -Content @(
        '## [3.0.0] - 2026-01-01', '', '',
        '### Adicionado', '', '', '- item a', '   ', '- item b', '', '',
        '---', '', '',
        '## [2.9.9] - 2025-01-01', '', '- item antigo'
    )
    $Notas = @(& $NotesScript -Version '3.0.0' -ChangelogPath $Changelog)
    if ($Notas[0] -ne '### Adicionado') {
        $Falhas += ('Primeira linha das notas deveria ser o titulo da secao, veio: [{0}]' -f $Notas[0])
    }
    for ($i = 1; $i -lt $Notas.Count; $i++) {
        if ($Notas[$i] -eq '' -and $Notas[$i - 1] -eq '') {
            $Falhas += ('Linhas em branco repetidas na posicao {0}.' -f $i)
            break
        }
    }
    $Fixa = [array]::IndexOf($Notas, '### Verificacao do download')
    if ($Fixa -lt 2 -or $Notas[$Fixa - 1] -ne '' -or $Notas[$Fixa - 2] -ne '- item b') {
        $Falhas += 'A secao fixa nao vem logo apos uma unica linha em branco.'
    }
    if ($Notas -contains '   ') {
        $Falhas += 'Linha so com espacos nao foi normalizada.'
    }

    Write-Host '[7/8] Esqueleto so com titulos de secao falha...'
    $Changelog = Write-TestChangelog -Name 'titulos.md' -Content @(
        '## [4.0.0] - 2026-01-01', '', '### Adicionado', '', '### Corrigido', '', '---'
    )
    if (-not (Test-Failure { & $NotesScript -Version '4.0.0' -ChangelogPath $Changelog })) {
        $Falhas += 'Entrada so com titulos de secao nao gerou erro.'
    }

    Write-Host '[8/8] Marcador - TODO bloqueia a publicacao...'
    $Changelog = Write-TestChangelog -Name 'todo.md' -Content @(
        '## [5.0.0] - 2026-01-01', '', '### Adicionado', '', '- item pronto', '- TODO: descrever'
    )
    if (-not (Test-Failure { & $NotesScript -Version '5.0.0' -ChangelogPath $Changelog })) {
        $Falhas += 'Entrada com - TODO nao gerou erro.'
    }
    $Changelog = Write-TestChangelog -Name 'todo-texto.md' -Content @(
        '## [5.0.1] - 2026-01-01', '', '- Notas recusam o marcador `- TODO` do esqueleto.'
    )
    try {
        & $NotesScript -Version '5.0.1' -ChangelogPath $Changelog | Out-Null
    }
    catch {
        $Falhas += 'Item que apenas cita o marcador TODO foi recusado.'
    }
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) das notas de release."
}

Write-Host 'PASSOU: notas de release extraidas do CHANGELOG.' -ForegroundColor Green
