#Requires -Version 5.1
<#
.SYNOPSIS
    Garante que a versao tem fonte unica e que a documentacao esta sincronizada.
#>
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$ManifestPath = Join-Path $Root 'src\SouzasDesk.psd1'
$Falhas = @()

Write-Host '[1/5] Validando o manifesto...'
$Manifest = Test-ModuleManifest -Path $ManifestPath -ErrorAction Stop
$Version = $Manifest.Version.ToString(3)

Import-Module -Name $ManifestPath -Force -ErrorAction Stop

$Esperadas = @(
    'Get-SDVersion', 'Get-SDDefaultDataFolder', 'Get-SDSystemInfo',
    'Get-SDNetworkInfo', 'Test-SDConnectivity', 'Test-SDValidTarget',
    'Export-SDReport', 'Write-SDAuditEvent', 'Invoke-SDAction',
    'Test-SDDnsResolution', 'Invoke-SDConnectivityCheck', 'Get-SDStorageInfo',
    'Get-SDServiceStatus', 'Get-SDPrinterInfo', 'Get-SDDeviceProblem',
    'Get-SDDriverSummary', 'Get-SDRecentEvent', 'Get-SDDiagnosticSummary',
    'Export-SDHtmlReport', 'Clear-SDOldData', 'Export-SDCompanyReport',
    'Get-SDSavedDiagnostic', 'ConvertTo-SDPlainText', 'Invoke-SDRepair',
    'Get-SDRepairCatalog', 'Get-SDRepairSuggestion', 'Checkpoint-SDRestorePoint', 'Test-SDAdministrator'
)
foreach ($Nome in $Esperadas) {
    if (-not (Get-Command -Name $Nome -Module 'SouzasDesk' -ErrorAction SilentlyContinue)) {
        $Falhas += "Funcao nao exportada pelo manifesto: $Nome"
    }
}

Write-Host '[2/5] Conferindo Get-SDVersion...'
if ((Get-SDVersion) -ne $Version) {
    $Falhas += 'Get-SDVersion difere do ModuleVersion do manifesto.'
}

Write-Host '[3/5] Procurando versoes fixas no codigo...'
$Codigo = @(
    Get-Item -LiteralPath (Join-Path $Root 'Start-SouzasDesk.ps1')
    Get-ChildItem -Path (Join-Path $Root 'src') -Recurse -File -Filter '*.psm1'
)
foreach ($Arquivo in $Codigo) {
    $Achados = @(Select-String -LiteralPath $Arquivo.FullName -Pattern '(?<![\d.])\d+\.\d+\.\d+(?![\d.])' |
        Where-Object { $_.Line -notmatch '^\s*#' })
    foreach ($Achado in $Achados) {
        $Falhas += ('Versao fixa em {0}:{1}' -f $Arquivo.Name, $Achado.LineNumber)
    }
}

Write-Host '[4/5] Conferindo documentacao...'
$Readme = Get-Content -LiteralPath (Join-Path $Root 'README.md') -Raw -Encoding UTF8
if ($Readme -notmatch [regex]::Escape("badge/Version-$Version-")) {
    $Falhas += "Badge de versao do README difere de $Version."
}
if ($Readme -notmatch [regex]::Escape("SOUZAS DESK | v$Version")) {
    $Falhas += "Exemplo do menu no README difere de v$Version."
}

$Changelog = Get-Content -LiteralPath (Join-Path $Root 'CHANGELOG.md') -Encoding UTF8
$Primeira = $Changelog | Where-Object { $_ -match '^## \[\d+\.\d+\.\d+\]' } | Select-Object -First 1
if ($Primeira -notmatch [regex]::Escape("## [$Version]")) {
    $Falhas += "A entrada mais recente do CHANGELOG nao e $Version."
}

$Roadmap = Get-Content -LiteralPath (Join-Path $Root 'docs\ROADMAP.md') -Raw -Encoding UTF8
if ($Roadmap -notmatch [regex]::Escape("| v$Version |")) {
    $Falhas += "ROADMAP nao lista a versao v$Version."
}

Write-Host '[5/5] Conferindo pasta de dados padrao...'
$Esperada = Join-Path $env:LOCALAPPDATA 'SouzasDesk'
if ((Get-SDDefaultDataFolder) -ne $Esperada) {
    $Falhas += 'Pasta de dados padrao diferente de %LOCALAPPDATA%\SouzasDesk.'
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) de versao."
}

Write-Host ("PASSOU: versao $Version sincronizada.") -ForegroundColor Green
