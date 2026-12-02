#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
<#
.SYNOPSIS
    Garante que a licenca, o NOTICE e os avisos legais da interface estao presentes.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$Falhas = @()

Write-Host '[1/4] Conferindo o arquivo LICENSE...'
$LicensePath = Join-Path $Root 'LICENSE'
if (-not (Test-Path -LiteralPath $LicensePath -PathType Leaf)) {
    $Falhas += 'Arquivo LICENSE ausente.'
}
else {
    $License = Get-Content -LiteralPath $LicensePath -Raw -Encoding UTF8
    foreach ($Trecho in @('GNU GENERAL PUBLIC LICENSE', 'Version 3, 29 June 2007', 'END OF TERMS AND CONDITIONS')) {
        if ($License -notmatch [regex]::Escape($Trecho)) {
            $Falhas += "LICENSE sem o trecho esperado: $Trecho"
        }
    }
}

Write-Host '[2/4] Conferindo o NOTICE e o termo adicional 7(b)...'
$Notice = Get-Content -LiteralPath (Join-Path $Root 'NOTICE') -Raw -Encoding UTF8
foreach ($Trecho in @('By Souzas Dev', 'GPL-3.0-only', 'Secao 7(b)', 'Appropriate Legal Notices')) {
    if ($Notice -notmatch [regex]::Escape($Trecho)) {
        $Falhas += "NOTICE sem o trecho esperado: $Trecho"
    }
}

Write-Host '[3/4] Conferindo os avisos legais exibidos no menu...'
Import-Module -Name (Join-Path $Root 'src\SouzasDesk.psd1') -Force -ErrorAction Stop
$Aviso = (Get-SDLegalNotice) -join "`n"
foreach ($Trecho in @('By Souzas Dev', 'GPLv3', 'SEM QUALQUER GARANTIA', 'LICENSE')) {
    if ($Aviso -notmatch [regex]::Escape($Trecho)) {
        $Falhas += "Aviso legal do menu sem o trecho: $Trecho"
    }
}
$Menu = Get-Content -LiteralPath (Join-Path $Root 'Start-SouzasDesk.ps1') -Raw -Encoding UTF8
if ($Menu -notmatch 'Get-SDLegalNotice') {
    $Falhas += 'Start-SouzasDesk.ps1 nao exibe Get-SDLegalNotice.'
}

Write-Host '[4/4] Conferindo cabecalhos SPDX no codigo...'
$Codigo = @(
    Get-Item -LiteralPath (Join-Path $Root 'Start-SouzasDesk.ps1')
    Get-ChildItem -Path (Join-Path $Root 'src') -Recurse -File |
        Where-Object { $_.Extension -in @('.psm1', '.psd1') }
    Get-ChildItem -Path (Join-Path $Root 'build') -Recurse -File -Filter '*.ps1'
)
foreach ($Arquivo in $Codigo) {
    $Inicio = (Get-Content -LiteralPath $Arquivo.FullName -TotalCount 5 -Encoding UTF8) -join "`n"
    if ($Inicio -notmatch 'SPDX-License-Identifier: GPL-3\.0-only') {
        $Falhas += ('Cabecalho SPDX ausente em {0}' -f $Arquivo.Name)
    }
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) de licenca."
}

Write-Host 'PASSOU: licenca, NOTICE e avisos legais conferidos.' -ForegroundColor Green
