#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Gera o pacote de distribuicao do Souzas Desk (zip + SHA256).
.DESCRIPTION
    Copia somente os arquivos necessarios para executar e conhecer o projeto,
    gera dist\SouzasDesk-vX.Y.Z.zip e dist\SouzasDesk-vX.Y.Z.zip.sha256.
    A versao e lida de src\SouzasDesk.psd1.
.PARAMETER OutputFolder
    Pasta de saida. Padrao: dist\ na raiz do repositorio.
.EXAMPLE
    .\build\New-SDPackage.ps1
#>
[CmdletBinding()]
param(
    [string]$OutputFolder
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputFolder)) {
    $OutputFolder = Join-Path $Root 'dist'
}

$Manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $Root 'src\SouzasDesk.psd1')
$Version = [string]$Manifest.ModuleVersion
$PackageName = 'SouzasDesk-v{0}' -f $Version

$Staging = Join-Path $OutputFolder $PackageName
$ZipPath = Join-Path $OutputFolder ($PackageName + '.zip')
$HashPath = $ZipPath + '.sha256'

if (Test-Path -LiteralPath $Staging) {
    Remove-Item -LiteralPath $Staging -Recurse -Force
}
foreach ($Old in @($ZipPath, $HashPath)) {
    if (Test-Path -LiteralPath $Old) {
        Remove-Item -LiteralPath $Old -Force
    }
}
New-Item -Path $Staging -ItemType Directory -Force | Out-Null

$Items = @(
    'Start-SouzasDesk.ps1',
    'Iniciar-SouzasDesk.cmd',
    'src',
    'docs',
    'README.md',
    'CHANGELOG.md',
    'SECURITY.md',
    'LICENSE',
    'NOTICE'
)
foreach ($Item in $Items) {
    $Source = Join-Path $Root $Item
    if (-not (Test-Path -LiteralPath $Source)) {
        throw ('Item obrigatorio ausente: {0}' -f $Item)
    }
    Copy-Item -LiteralPath $Source -Destination $Staging -Recurse -Force
}

Compress-Archive -Path (Join-Path $Staging '*') -DestinationPath $ZipPath -CompressionLevel Optimal
Remove-Item -LiteralPath $Staging -Recurse -Force

$Hash = (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$Line = '{0}  {1}' -f $Hash, (Split-Path -Leaf $ZipPath)
[System.IO.File]::WriteAllText($HashPath, $Line + "`n", (New-Object System.Text.UTF8Encoding($false)))

Write-Host ('Pacote: {0}' -f $ZipPath)
Write-Host ('SHA256: {0}' -f $Hash)

[pscustomobject]@{
    Version  = $Version
    ZipPath  = $ZipPath
    HashPath = $HashPath
    Sha256   = $Hash
}
