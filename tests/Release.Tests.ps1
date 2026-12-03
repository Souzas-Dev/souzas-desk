#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
<#
.SYNOPSIS
    Garante que build\New-SDRelease.ps1 prepara uma versao valida (Issue #30).
.DESCRIPTION
    Roda o script sobre copias temporarias do repositorio e confere o
    resultado com o proprio tests\Version.Tests.ps1 da copia. Nada e gravado
    no repositorio real: os hashes dos arquivos sao comparados no final.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$ReleaseScript = Join-Path $Root 'build\New-SDRelease.ps1'
$NotesScript = Join-Path $Root 'build\Get-SDReleaseNotes.ps1'
$Falhas = @()

$Temp = Join-Path ([System.IO.Path]::GetTempPath()) ('sd-release-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp -Force | Out-Null

$Current = [version][string](Import-PowerShellDataFile -LiteralPath (Join-Path $Root 'src\SouzasDesk.psd1')).ModuleVersion
$Next = '{0}.{1}.{2}' -f $Current.Major, $Current.Minor, ($Current.Build + 1)
$Rotulo = '## [N' + [char]0x00E3 + 'o lan' + [char]0x00E7 + 'ado]'

function Get-SDTreeHash {
    param([string]$Path)
    Get-ChildItem -LiteralPath $Path -Recurse -File |
        Where-Object { $_.FullName -notmatch '\\(\.git|dist)\\' } |
        Sort-Object FullName |
        ForEach-Object { '{0}={1}' -f $_.FullName.Substring($Path.Length), (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
}

# Copia minima para o Version.Tests.ps1 rodar: codigo, docs conferidas e o teste.
function Copy-SDRepository {
    param([string]$Name)
    $Dest = Join-Path $Temp $Name
    New-Item -ItemType Directory -Path (Join-Path $Dest 'docs') -Force | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $Dest 'tests') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $Root 'src') -Destination $Dest -Recurse
    foreach ($Item in @('Start-SouzasDesk.ps1', 'README.md', 'CHANGELOG.md', 'docs\ROADMAP.md', 'tests\Version.Tests.ps1')) {
        Copy-Item -LiteralPath (Join-Path $Root $Item) -Destination (Join-Path $Dest $Item)
    }
    return $Dest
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

# Retorna a mensagem do erro (vazia se nao houve erro), para conferir o motivo
# da recusa e nao apenas que ela aconteceu.
function Get-SDFailureMessage {
    param([scriptblock]$Action)
    try {
        & $Action | Out-Null
        return ''
    }
    catch {
        return $_.Exception.Message
    }
}

function Get-SDFileFormat {
    param([string]$Path)
    $Bytes = [System.IO.File]::ReadAllBytes($Path)
    $Text = [System.Text.Encoding]::UTF8.GetString($Bytes)
    [PSCustomObject]@{
        Bom  = $Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF
        Crlf = $Text.Contains("`r`n")
    }
}

$RealAntes = Get-SDTreeHash -Path $Root

try {
    Write-Host '[1/7] Preparando a proxima versao numa copia...'
    $Copy = Copy-SDRepository -Name 'ok'
    # Frase historica com a versao atual: nao pode ser trocada (Issue #39).
    $Historico = "Registro historico: o pacote da v$Current foi validado manualmente."
    [System.IO.File]::AppendAllText((Join-Path $Copy 'README.md'), ($Historico + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    $ChangelogPath = Join-Path $Copy 'CHANGELOG.md'
    $Linhas = @(Get-Content -LiteralPath $ChangelogPath -Encoding UTF8)
    if ($Linhas -notcontains $Rotulo) {
        # Garante o caminho "Nao lancado" mesmo se o CHANGELOG real nao tiver a secao.
        $Indice = [array]::IndexOf($Linhas, ($Linhas | Where-Object { $_ -match '^## \[\d+\.\d+\.\d+\]' } | Select-Object -First 1))
        $Novas = @($Linhas[0..($Indice - 1)]) + @($Rotulo, '', '- item pronto', '', '---', '') + @($Linhas[$Indice..($Linhas.Count - 1)])
        [System.IO.File]::WriteAllText($ChangelogPath, (($Novas -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    }
    $Res = & $ReleaseScript -Version $Next -Focus 'Foco de teste' -Date '2026-12-31' -RepoRoot $Copy -SkipTests 6>$null
    if ($Res.ChangedFiles.Count -ne 4) {
        $Falhas += ('Esperados 4 arquivos alterados, vieram {0}.' -f $Res.ChangedFiles.Count)
    }

    Write-Host '[2/7] Version.Tests.ps1 da copia aceita a nova versao...'
    try {
        & (Join-Path $Copy 'tests\Version.Tests.ps1') 6>$null
    }
    catch {
        $Falhas += ('Version.Tests.ps1 falhou na copia: {0}' -f $_.Exception.Message)
    }
    $Readme = Get-Content -LiteralPath (Join-Path $Copy 'README.md') -Raw -Encoding UTF8
    if (-not $Readme.Contains($Historico)) {
        $Falhas += 'Frase historica com a versao anterior foi alterada no README.'
    }
    $AvisoNovo = '**Vers' + [char]0x00E3 + "o atual:** a v$Next "
    foreach ($Trecho in @($AvisoNovo, "SouzasDesk-v$Next.zip", "| v$Next | Foco de teste | Implementada |")) {
        if (-not $Readme.Contains($Trecho)) { $Falhas += "README sem o trecho: $Trecho" }
    }
    if ($Readme.Contains("SouzasDesk-v$Current.zip")) {
        $Falhas += 'README ainda tem exemplos do zip da versao anterior.'
    }
    $Primeira = @(Get-Content -LiteralPath $ChangelogPath -Encoding UTF8) |
        Where-Object { $_.StartsWith('## [', [StringComparison]::Ordinal) } | Select-Object -First 1
    if ($Primeira -ne "## [$Next] - 2026-12-31") {
        $Falhas += "Secao Nao lancado nao virou a entrada da versao (veio: $Primeira)."
    }

    Write-Host '[3/7] Formato dos arquivos preservado...'
    $Psd1 = Get-SDFileFormat -Path (Join-Path $Copy 'src\SouzasDesk.psd1')
    if (-not $Psd1.Bom -or -not $Psd1.Crlf) { $Falhas += 'Manifesto perdeu BOM ou CRLF.' }
    foreach ($Md in @('README.md', 'CHANGELOG.md', 'docs\ROADMAP.md')) {
        $Fmt = Get-SDFileFormat -Path (Join-Path $Copy $Md)
        if ($Fmt.Bom -or $Fmt.Crlf) { $Falhas += "$Md ganhou BOM ou CRLF." }
    }

    Write-Host '[4/7] Sem secao Nao lancado: esqueleto com - TODO, recusado nas notas...'
    $Copy = Copy-SDRepository -Name 'esqueleto'
    $ChangelogPath = Join-Path $Copy 'CHANGELOG.md'
    $Sem = @(Get-Content -LiteralPath $ChangelogPath -Encoding UTF8)
    $Inicio = [array]::IndexOf($Sem, $Rotulo)
    if ($Inicio -ge 0) {
        $Fim = $Inicio + 1
        while ($Fim -lt $Sem.Count -and $Sem[$Fim] -ne '---') { $Fim++ }
        $Sem = @($Sem[0..($Inicio - 1)]) + @($Sem[($Fim + 2)..($Sem.Count - 1)])
        [System.IO.File]::WriteAllText($ChangelogPath, (($Sem -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    }
    & $ReleaseScript -Version $Next -Focus 'Foco' -Date '2026-12-31' -RepoRoot $Copy -SkipTests 6>$null 3>$null | Out-Null
    $Conteudo = Get-Content -LiteralPath $ChangelogPath -Raw -Encoding UTF8
    if (-not $Conteudo.Contains("## [$Next] - 2026-12-31") -or -not $Conteudo.Contains('- TODO')) {
        $Falhas += 'Esqueleto da entrada nao foi criado.'
    }
    if (-not (Test-Failure { & $NotesScript -Version $Next -ChangelogPath $ChangelogPath })) {
        $Falhas += 'Notas da release aceitaram o esqueleto com - TODO.'
    }
    try {
        & (Join-Path $Copy 'tests\Version.Tests.ps1') 6>$null
    }
    catch {
        $Falhas += ('Version.Tests.ps1 falhou com o esqueleto: {0}' -f $_.Exception.Message)
    }

    Write-Host '[5/7] Versao menor ou igual e entrada duplicada sao recusadas...'
    $Copy = Copy-SDRepository -Name 'recusas'
    foreach ($Antiga in @([string]$Current, '0.0.1')) {
        $Msg = Get-SDFailureMessage { & $ReleaseScript -Version $Antiga -Focus 'x' -RepoRoot $Copy -SkipTests 6>$null }
        if (-not $Msg.Contains('precisa ser maior')) {
            $Falhas += ('Versao {0} nao foi recusada por ser menor ou igual (erro: [{1}]).' -f $Antiga, $Msg)
        }
    }
    if (-not (Test-Failure { & $ReleaseScript -Version $Next -Focus 'a | b' -RepoRoot $Copy -SkipTests 6>$null })) {
        $Falhas += 'Foco com "|" foi aceito.'
    }
    Add-Content -LiteralPath (Join-Path $Copy 'CHANGELOG.md') -Value "## [$Next] - 2020-01-01" -Encoding UTF8
    $Antes = Get-SDTreeHash -Path $Copy
    $Msg = Get-SDFailureMessage { & $ReleaseScript -Version $Next -Focus 'x' -RepoRoot $Copy -SkipTests 6>$null }
    if (-not $Msg.Contains('ja tem uma entrada')) {
        $Falhas += ('Entrada duplicada no CHANGELOG nao foi recusada (erro: [{0}]).' -f $Msg)
    }
    if (Compare-Object @($Antes) @(Get-SDTreeHash -Path $Copy)) {
        $Falhas += 'Uma recusa alterou arquivos.'
    }

    Write-Host '[6/7] Ponto ausente no README: nada e gravado...'
    $Copy = Copy-SDRepository -Name 'atomico'
    $ReadmePath = Join-Path $Copy 'README.md'
    $Texto = [System.IO.File]::ReadAllText($ReadmePath).Replace("badge/Version-$Current-", 'badge/Version-sem-')
    [System.IO.File]::WriteAllText($ReadmePath, $Texto, (New-Object System.Text.UTF8Encoding($false)))
    $Antes = Get-SDTreeHash -Path $Copy
    if (-not (Test-Failure { & $ReleaseScript -Version $Next -Focus 'x' -RepoRoot $Copy -SkipTests 6>$null })) {
        $Falhas += 'README sem badge nao gerou erro.'
    }
    if (Compare-Object @($Antes) @(Get-SDTreeHash -Path $Copy)) {
        $Falhas += 'Falha de validacao deixou arquivos alterados.'
    }

    Write-Host '[7/7] -WhatIf nao grava nada...'
    $Copy = Copy-SDRepository -Name 'whatif'
    $Antes = Get-SDTreeHash -Path $Copy
    & $ReleaseScript -Version $Next -Focus 'x' -RepoRoot $Copy -SkipTests -WhatIf 6>$null | Out-Null
    if (Compare-Object @($Antes) @(Get-SDTreeHash -Path $Copy)) {
        $Falhas += '-WhatIf alterou arquivos.'
    }
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

if (Compare-Object @($RealAntes) @(Get-SDTreeHash -Path $Root)) {
    $Falhas += 'O repositorio real foi alterado pelo teste.'
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) da preparacao de release."
}

Write-Host 'PASSOU: preparacao de release validada.' -ForegroundColor Green
