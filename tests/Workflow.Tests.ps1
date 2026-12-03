#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
<#
.SYNOPSIS
    Confere os controles de seguranca dos workflows do GitHub Actions (Issue #36).
.DESCRIPTION
    O workflow de release so roda ao enviar uma tag. Este teste roda em todo PR
    e garante, lendo o YAML como texto:
      - permissoes padrao somente de leitura nos dois workflows;
      - permissoes de escrita e id-token apenas no job de release;
      - checkout sem persistir credenciais;
      - atestado de procedencia com action fixada por SHA, verificado antes
        de publicar, sobre o zip com o nome gerado por New-SDPackage.ps1;
      - todo tests\*.Tests.ps1 chamado por um passo do ci.yml.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$Falhas = @()

$CiPath = Join-Path $Root '.github\workflows\ci.yml'
$ReleasePath = Join-Path $Root '.github\workflows\release.yml'
$Ci = @(Get-Content -LiteralPath $CiPath -Encoding UTF8)
$Release = @(Get-Content -LiteralPath $ReleasePath -Encoding UTF8)

# Linhas filhas de um cabecalho YAML: as seguintes com indentacao maior,
# ignorando comentarios e linhas vazias.
function Get-SDYamlChild {
    param([string[]]$Lines, [int]$Index)
    $Indent = $Lines[$Index].Length - $Lines[$Index].TrimStart().Length
    $Child = @()
    for ($i = $Index + 1; $i -lt $Lines.Count; $i++) {
        $Text = $Lines[$i].Trim()
        if ($Text -eq '' -or $Text.StartsWith('#', [StringComparison]::Ordinal)) { continue }
        $Atual = $Lines[$i].Length - $Lines[$i].TrimStart().Length
        if ($Atual -le $Indent) { break }
        $Child += $Lines[$i]
    }
    return , $Child
}

function Find-SDLine {
    param([string[]]$Lines, [string]$Exact, [int]$Start = 0)
    for ($i = $Start; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -eq $Exact) { return $i }
    }
    return -1
}

# Mapa "chave: valor" de um bloco de permissoes, sem comentarios.
function Get-SDPermission {
    param([string[]]$Block)
    $Map = @{}
    foreach ($Line in $Block) {
        $Text = ($Line -split '#')[0].Trim()
        if ($Text -match '^([a-z-]+):\s*([a-z]+)$') { $Map[$Matches[1]] = $Matches[2] }
    }
    return $Map
}

function Test-SDPermission {
    param([hashtable]$Actual, [hashtable]$Expected, [string]$Where)
    $Erros = @()
    foreach ($Key in $Expected.Keys) {
        if ($Actual[$Key] -ne $Expected[$Key]) {
            $Erros += ('{0}: esperado {1}: {2}, veio [{3}].' -f $Where, $Key, $Expected[$Key], $Actual[$Key])
        }
    }
    foreach ($Key in $Actual.Keys) {
        if (-not $Expected.ContainsKey($Key)) {
            $Erros += ('{0}: permissao extra {1}: {2}.' -f $Where, $Key, $Actual[$Key])
        }
    }
    return , $Erros
}

Write-Host '[1/6] Permissoes padrao somente de leitura...'
foreach ($Wf in @(@{ Name = 'ci.yml'; Lines = $Ci }, @{ Name = 'release.yml'; Lines = $Release })) {
    $Idx = Find-SDLine -Lines $Wf.Lines -Exact 'permissions:'
    if ($Idx -lt 0) {
        $Falhas += "$($Wf.Name) sem bloco permissions no nivel do workflow."
        continue
    }
    $Perm = Get-SDPermission -Block (Get-SDYamlChild -Lines $Wf.Lines -Index $Idx)
    $Falhas += Test-SDPermission -Actual $Perm -Expected @{ contents = 'read' } -Where $Wf.Name
}

Write-Host '[2/6] Escrita e id-token somente no job de release...'
$JobIdx = Find-SDLine -Lines $Release -Exact '  release:'
$PermIdx = Find-SDLine -Lines $Release -Exact '    permissions:' -Start ([Math]::Max($JobIdx, 0))
if ($JobIdx -lt 0 -or $PermIdx -lt 0) {
    $Falhas += 'Job release sem bloco permissions.'
}
else {
    $Perm = Get-SDPermission -Block (Get-SDYamlChild -Lines $Release -Index $PermIdx)
    $Falhas += Test-SDPermission -Actual $Perm -Where 'job release' -Expected @{
        contents = 'write'; 'id-token' = 'write'; attestations = 'write'
    }
}
foreach ($Wf in @(@{ Name = 'ci.yml'; Lines = $Ci }, @{ Name = 'release.yml'; Lines = $Release })) {
    $Qtd = @($Wf.Lines | Where-Object { ($_ -split '#')[0] -match '^\s*id-token:\s*write' }).Count
    $Esperado = 0
    if ($Wf.Name -eq 'release.yml') { $Esperado = 1 }
    if ($Qtd -ne $Esperado) {
        $Falhas += ('{0}: id-token: write aparece {1} vez(es), esperado {2}.' -f $Wf.Name, $Qtd, $Esperado)
    }
}

Write-Host '[3/6] Checkout sem persistir credenciais...'
foreach ($Wf in @(@{ Name = 'ci.yml'; Lines = $Ci }, @{ Name = 'release.yml'; Lines = $Release })) {
    for ($i = 0; $i -lt $Wf.Lines.Count; $i++) {
        if ($Wf.Lines[$i] -match '^\s*uses:\s*actions/checkout@') {
            $Bloco = ($Wf.Lines[$i..([Math]::Min($i + 3, $Wf.Lines.Count - 1))]) -join "`n"
            if ($Bloco -notmatch 'persist-credentials:\s*false') {
                $Falhas += ('{0}:{1} checkout sem persist-credentials: false.' -f $Wf.Name, ($i + 1))
            }
        }
    }
}

Write-Host '[4/6] Atestado com action fixada por SHA e caminho do pacote...'
$Uses = @($Release | Where-Object { $_ -match '^\s*uses:\s*actions/attest' })
if ($Uses.Count -ne 1) {
    $Falhas += ('Esperada 1 action de atestado no release.yml, vieram {0}.' -f $Uses.Count)
}
elseif ($Uses[0] -notmatch '^\s*uses:\s*actions/attest@[0-9a-f]{40}(\s|$)') {
    $Falhas += "Action de atestado nao esta fixada por SHA de 40 caracteres: $($Uses[0].Trim())"
}
$Subject = @($Release | Where-Object { $_ -match '^\s*subject-path:' })
if ($Subject.Count -ne 1 -or $Subject[0].Trim() -ne 'subject-path: dist/SouzasDesk-v*.zip') {
    $Falhas += 'subject-path do atestado difere de dist/SouzasDesk-v*.zip.'
}
# O caminho acima precisa continuar igual ao que o build gera.
$Package = Get-Content -LiteralPath (Join-Path $Root 'build\New-SDPackage.ps1') -Raw -Encoding UTF8
if (-not $Package.Contains("Join-Path `$Root 'dist'") -or -not $Package.Contains("'SouzasDesk-v{0}' -f `$Version")) {
    $Falhas += 'New-SDPackage.ps1 mudou a pasta ou o nome do pacote; ajuste o subject-path do atestado.'
}

Write-Host '[5/6] Ordem: pacote, atestado, verificacao e publicacao...'
$Ordem = @('Gerar pacote', 'Gerar atestado de procedencia', 'Verificar atestado de procedencia', 'Publicar release')
$Posicoes = @()
foreach ($Nome in $Ordem) {
    $Posicoes += Find-SDLine -Lines $Release -Exact ('      - name: {0}' -f $Nome)
}
if ($Posicoes -contains -1) {
    $Falhas += ('Passo ausente no release.yml: {0}' -f (($Ordem | Where-Object { $Posicoes[[array]::IndexOf($Ordem, $_)] -eq -1 }) -join ', '))
}
else {
    for ($i = 1; $i -lt $Posicoes.Count; $i++) {
        if ($Posicoes[$i] -le $Posicoes[$i - 1]) {
            $Falhas += ('Passo "{0}" deveria vir depois de "{1}".' -f $Ordem[$i], $Ordem[$i - 1])
        }
    }
    $Verifica = (Get-SDYamlChild -Lines $Release -Index $Posicoes[2]) -join "`n"
    foreach ($Trecho in @('gh attestation verify', '--repo', '--signer-workflow', '.github/workflows/release.yml', '--source-ref', '--deny-self-hosted-runners', 'exit $LASTEXITCODE')) {
        if (-not $Verifica.Contains($Trecho)) {
            $Falhas += "Passo de verificacao sem: $Trecho"
        }
    }
}

Write-Host '[6/6] Todo teste em tests\ e chamado pelo ci.yml...'
$CiTexto = $Ci -join "`n"
foreach ($Teste in @(Get-ChildItem -Path $PSScriptRoot -Filter '*.Tests.ps1')) {
    if (-not $CiTexto.Contains('.\tests\' + $Teste.Name)) {
        $Falhas += "ci.yml nao executa tests\$($Teste.Name)."
    }
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) dos workflows."
}

Write-Host 'PASSOU: controles de seguranca dos workflows conferidos.' -ForegroundColor Green
