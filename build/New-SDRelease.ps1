#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Prepara os arquivos de uma nova versao do Souzas Desk.
.DESCRIPTION
    Atualiza a versao em todos os pontos conferidos por tests\Version.Tests.ps1
    e nos demais pontos do README:
      - ModuleVersion em src\SouzasDesk.psd1;
      - badge, menu de exemplo, aviso "Versao atual" e exemplos do zip no README;
      - nova linha nas tabelas de versoes do README e do docs\ROADMAP.md;
      - CHANGELOG: "## [Nao lancado]" vira "## [X.Y.Z] - AAAA-MM-DD"; sem essa
        secao, cria um esqueleto com "- TODO", que build\Get-SDReleaseNotes.ps1
        recusa publicar ate ser preenchido.
    Todos os pontos sao validados antes de gravar: se algum nao for encontrado,
    nenhum arquivo e alterado. BOM e fim de linha de cada arquivo sao mantidos.
    Ao final executa todos os tests\*.Tests.ps1.
    Nao executa operacoes Git (branch, commit, tag): elas continuam manuais.
.PARAMETER Version
    Nova versao no formato X.Y.Z, sem o prefixo "v". Deve ser maior que a atual.
.PARAMETER Focus
    Foco da versao, usado nas tabelas do README e do ROADMAP.
.PARAMETER Date
    Data da entrada do CHANGELOG (AAAA-MM-DD). Padrao: hoje.
.PARAMETER RepoRoot
    Raiz do repositorio. Padrao: pasta pai de build\. Usado pelos testes.
.PARAMETER SkipTests
    Nao executa os testes ao final.
.EXAMPLE
    .\build\New-SDRelease.ps1 -Version 0.1.3 -Focus 'Processo de release e documentacao' -WhatIf
.EXAMPLE
    .\build\New-SDRelease.ps1 -Version 0.1.3 -Focus 'Processo de release e documentacao'
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d+\.\d+\.\d+$')]
    [string]$Version,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Focus,

    [ValidatePattern('^\d{4}-\d{2}-\d{2}$')]
    [string]$Date = (Get-Date -Format 'yyyy-MM-dd'),

    [string]$RepoRoot,

    [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = Split-Path -Parent $PSScriptRoot
}
$RepoRoot = (Resolve-Path -LiteralPath $RepoRoot).ProviderPath

# Le o arquivo guardando BOM e fim de linha, para regravar no mesmo formato
# (.ps1/.psd1 em UTF-8 com BOM + CRLF; .md em UTF-8 + LF).
function Read-SDTextFile {
    param([string]$Path)
    $Bytes = [System.IO.File]::ReadAllBytes($Path)
    $Bom = $Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF
    $Text = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($Bytes)
    if ($Bom) { $Text = $Text.Substring(1) }
    $Eol = "`n"
    if ($Text.Contains("`r`n")) { $Eol = "`r`n" }
    $Lines = New-Object 'System.Collections.Generic.List[string]'
    $Lines.AddRange([string[]]($Text -split "`r?`n"))
    [PSCustomObject]@{
        Path  = $Path
        Bom   = $Bom
        Eol   = $Eol
        Lines = $Lines
    }
}

function Write-SDTextFile {
    param([object]$File)
    $Text = [string]::Join($File.Eol, $File.Lines.ToArray())
    [System.IO.File]::WriteAllText($File.Path, $Text, (New-Object System.Text.UTF8Encoding($File.Bom)))
}

# Substitui texto literal (sem regex nem curinga) e exige ao menos uma ocorrencia.
function Edit-SDLiteral {
    param([object]$File, [string]$Old, [string]$New, [string]$Description)
    $Count = 0
    for ($i = 0; $i -lt $File.Lines.Count; $i++) {
        if ($File.Lines[$i].Contains($Old)) {
            $File.Lines[$i] = $File.Lines[$i].Replace($Old, $New)
            $Count++
        }
    }
    if ($Count -eq 0) {
        throw ('{0} nao encontrado em {1} (procurado: "{2}").' -f $Description, (Split-Path -Leaf $File.Path), $Old)
    }
}

# Acrescenta a linha da nova versao logo apos a linha "| vANTERIOR |" da tabela.
function Add-SDVersionRow {
    param([object]$File, [string]$Previous, [string]$Row)
    $Prefix = '| v{0} |' -f $Previous
    for ($i = 0; $i -lt $File.Lines.Count; $i++) {
        if ($File.Lines[$i].StartsWith($Prefix, [StringComparison]::Ordinal)) {
            $File.Lines.Insert($i + 1, $Row)
            return
        }
    }
    throw ('Linha "{0}" nao encontrada na tabela de versoes de {1}.' -f $Prefix, (Split-Path -Leaf $File.Path))
}

# --- Validacoes -------------------------------------------------------------

$Parsed = [datetime]::MinValue
if (-not [datetime]::TryParseExact($Date, 'yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::None, [ref]$Parsed)) {
    throw "Data invalida: $Date."
}
if ($Focus.Contains('|') -or $Focus.Contains("`n") -or $Focus.Contains("`r")) {
    throw 'O foco nao pode conter "|" nem quebras de linha (quebraria a tabela Markdown).'
}
$Focus = $Focus.Trim()

$Paths = [ordered]@{
    Manifest  = Join-Path $RepoRoot 'src\SouzasDesk.psd1'
    Readme    = Join-Path $RepoRoot 'README.md'
    Changelog = Join-Path $RepoRoot 'CHANGELOG.md'
    Roadmap   = Join-Path $RepoRoot 'docs\ROADMAP.md'
}
foreach ($Path in $Paths.Values) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Arquivo nao encontrado: $Path"
    }
}

$Previous = [string](Import-PowerShellDataFile -LiteralPath $Paths.Manifest).ModuleVersion
if ([version]$Version -le [version]$Previous) {
    throw "A nova versao ($Version) precisa ser maior que a atual ($Previous)."
}

# --- Monta o novo conteudo em memoria ---------------------------------------

$Manifest = Read-SDTextFile -Path $Paths.Manifest
$Found = $false
for ($i = 0; $i -lt $Manifest.Lines.Count; $i++) {
    $Match = [regex]::Match($Manifest.Lines[$i], "^(\s*ModuleVersion\s*=\s*')([^']*)('.*)$")
    if ($Match.Success) {
        $Manifest.Lines[$i] = $Match.Groups[1].Value + $Version + $Match.Groups[3].Value
        $Found = $true
        break
    }
}
if (-not $Found) { throw 'ModuleVersion nao encontrado no manifesto.' }

$Readme = Read-SDTextFile -Path $Paths.Readme
Edit-SDLiteral -File $Readme -Old "badge/Version-$Previous-" -New "badge/Version-$Version-" -Description 'Badge de versao'
Edit-SDLiteral -File $Readme -Old "SOUZAS DESK | v$Previous" -New "SOUZAS DESK | v$Version" -Description 'Menu de exemplo'
# Ancorado no rotulo completo: "a vX.Y.Z " sozinho tambem casaria com
# "da vX.Y.Z " em frases historicas do README (Issue #39).
$Aviso = '**Vers' + [char]0x00E3 + 'o atual:** a v'
Edit-SDLiteral -File $Readme -Old "$Aviso$Previous " -New "$Aviso$Version " -Description 'Aviso de versao atual'
Edit-SDLiteral -File $Readme -Old "SouzasDesk-v$Previous.zip" -New "SouzasDesk-v$Version.zip" -Description 'Exemplos do pacote zip'
$Row = '| v{0} | {1} | Implementada |' -f $Version, $Focus
Add-SDVersionRow -File $Readme -Previous $Previous -Row $Row

$Roadmap = Read-SDTextFile -Path $Paths.Roadmap
Add-SDVersionRow -File $Roadmap -Previous $Previous -Row $Row

$Changelog = Read-SDTextFile -Path $Paths.Changelog
$Header = '## [{0}] - {1}' -f $Version, $Date
# "Nao lancado" com acentos montado por codigo: a comparacao nao depende da
# codificacao com que o PowerShell 5.1 leu este script.
$Rotulo = '## [N' + [char]0x00E3 + 'o lan' + [char]0x00E7 + 'ado]'
$Unreleased = -1
$FirstVersion = -1
for ($i = 0; $i -lt $Changelog.Lines.Count; $i++) {
    $Line = $Changelog.Lines[$i]
    if ($Line.StartsWith(('## [{0}]' -f $Version), [StringComparison]::Ordinal)) {
        throw "O CHANGELOG ja tem uma entrada para $Version."
    }
    if ($Unreleased -lt 0 -and $Line.Trim() -eq $Rotulo) { $Unreleased = $i }
    if ($FirstVersion -lt 0 -and [regex]::IsMatch($Line, '^## \[\d+\.\d+\.\d+\]')) { $FirstVersion = $i }
}

if ($Unreleased -ge 0) {
    $Changelog.Lines[$Unreleased] = $Header
    $ChangelogAction = 'secao Nao lancado convertida'
}
else {
    if ($FirstVersion -lt 0) { throw 'Nenhuma entrada de versao encontrada no CHANGELOG.' }
    $Skeleton = @(
        $Header, '',
        '### Adicionado', '',
        '- TODO: descrever as mudancas desta versao.', '',
        '---', ''
    )
    $Changelog.Lines.InsertRange($FirstVersion, [string[]]$Skeleton)
    $ChangelogAction = 'esqueleto com - TODO criado'
}

# --- Grava ------------------------------------------------------------------

$Changed = @()
foreach ($File in @($Manifest, $Readme, $Roadmap, $Changelog)) {
    $Relative = $File.Path.Substring($RepoRoot.Length).TrimStart('\')
    if ($PSCmdlet.ShouldProcess($Relative, "Atualizar para a versao $Version")) {
        Write-SDTextFile -File $File
        $Changed += $Relative
    }
}

$Result = [PSCustomObject]@{
    PreviousVersion = $Previous
    Version         = $Version
    Changelog       = $ChangelogAction
    ChangedFiles    = $Changed
    TestsRun        = $false
}

if ($Changed.Count -eq 0) {
    return $Result
}

Write-Host ("Versao {0} -> {1}. CHANGELOG: {2}." -f $Previous, $Version, $ChangelogAction)

if (-not $SkipTests) {
    # Os testes rodam no mesmo processo: se este script pode ser executado,
    # os testes do mesmo repositorio tambem podem, sem mexer na politica.
    $Failures = @()
    foreach ($Test in @(Get-ChildItem -Path (Join-Path $RepoRoot 'tests') -Filter '*.Tests.ps1' | Sort-Object Name)) {
        Write-Host ("=== {0}" -f $Test.Name)
        try {
            & $Test.FullName
        }
        catch {
            $Failures += ('{0}: {1}' -f $Test.Name, $_.Exception.Message)
        }
    }
    $Result.TestsRun = $true
    if ($Failures.Count -gt 0) {
        $Failures | ForEach-Object { Write-Warning $_ }
        throw ("{0} teste(s) falharam. Os arquivos ja foram alterados; revise com git diff." -f $Failures.Count)
    }
    Write-Host 'Todos os testes passaram.' -ForegroundColor Green
}

if ($ChangelogAction -like 'esqueleto*') {
    Write-Warning 'Preencha a entrada do CHANGELOG: as notas da release sao recusadas enquanto houver "- TODO".'
}

$Result
