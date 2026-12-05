#Requires -Version 5.1
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$NetworkModule = Import-Module (Join-Path $Root 'src\Modules\NetworkInfo.psm1') -Force -PassThru
Import-Module (Join-Path $Root 'src\Modules\Reporting.psm1') -Force
Import-Module (Join-Path $Root 'src\Modules\Audit.psm1') -Force

$Falhas = @()

Write-Host '[1/4] Validacao de destinos...'

$Validador = Get-Command Test-SDValidTarget -ErrorAction SilentlyContinue

if (-not $Validador) {
    $Falhas += 'Funcao Test-SDValidTarget ainda nao implementada.'
}
else {
    foreach ($Target in @('localhost', 'example.com', '127.0.0.1', '::1')) {
        if (-not (Test-SDValidTarget -Target $Target)) {
            $Falhas += "Destino valido recusado: $Target"
        }
    }

    foreach ($Target in @('host..example', 'host-', '256.1.1.1', 'bad host')) {
        if (Test-SDValidTarget -Target $Target) {
            $Falhas += "Destino invalido aceito: $Target"
        }
    }
}

$Temp = Join-Path $env:TEMP ('SD-Resilience-' + [guid]::NewGuid().ToString('N'))

try {
    New-Item -ItemType Directory -Path $Temp -Force | Out-Null

    Write-Host '[2/4] Relatorio com dados incompletos...'

    $Invalido = Join-Path $Temp 'incompleto'
    $Rejeitou = $false

    try {
        $null = Export-SDReport -SystemInfo ([pscustomobject]@{
            Versao = '11'
        }) -DataFolder $Invalido
    }
    catch {
        $Rejeitou = $true
    }

    if (-not $Rejeitou) {
        $Falhas += 'Relatorio incompleto foi aceito.'
    }

    if (Test-Path (Join-Path $Invalido 'reports')) {
        $Falhas += 'Relatorio invalido criou arquivos ou diretorios.'
    }

    Write-Host '[3/4] Falhas de armazenamento...'

    $Bloqueado = Join-Path $Temp 'arquivo.txt'
    Set-Content -LiteralPath $Bloqueado -Value 'teste'

    $Sistema = [pscustomobject]@{ Sistema = 'Windows Teste' }

    $ErroRelatorio = $false
    try {
        $null = Export-SDReport -SystemInfo $Sistema -DataFolder $Bloqueado
    }
    catch {
        $ErroRelatorio = $true
    }

    if (-not $ErroRelatorio) {
        $Falhas += 'Falha de armazenamento do JSON nao foi propagada.'
    }

    $ErroAuditoria = $false
    try {
        Write-SDAuditEvent -Action TESTE -Status OK -DataFolder $Bloqueado
    }
    catch {
        $ErroAuditoria = $true
    }

    if (-not $ErroAuditoria) {
        $Falhas += 'Falha de armazenamento do CSV nao foi propagada.'
    }
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host '[4/4] Consulta de rede alternativa...'

function ConvertTo-NetworkKey {
    param([object[]]$Rows)
    @($Rows | ForEach-Object {
            $Dns = @(([string]$_.DNS) -split ',\s*' | Where-Object { $_ } | Sort-Object) -join ','
            '{0}|{1}|{2}|{3}' -f $_.Interface, $_.IPv4, $_.Gateway, $Dns
        } | Sort-Object)
}

$Fallback = @(Get-SDNetworkInfoFallback)
$PrimaryWorks = $true
try {
    $null = Get-NetIPConfiguration -ErrorAction Stop
}
catch {
    # Mesmo erro visto no runner do GitHub: so o caminho alternativo e comparavel.
    $PrimaryWorks = $false
    Write-Host '  Get-NetIPConfiguration falhou neste ambiente; comparacao ignorada.'
}
if ($PrimaryWorks) {
    $PrimaryKeys = ConvertTo-NetworkKey @(Get-SDNetworkInfo)
    $FallbackKeys = ConvertTo-NetworkKey $Fallback
    if (($PrimaryKeys -join "`n") -ne ($FallbackKeys -join "`n")) {
        $Falhas += ('Consulta alternativa difere da principal. Principal: {0} | Alternativa: {1}' -f ($PrimaryKeys -join '; '), ($FallbackKeys -join '; '))
    }
}

# Simula a falha conhecida do Get-NetIPConfiguration.
& $NetworkModule { $script:IPConfigurationProvider = { throw 'Exception setting "NetAdapter": Cannot convert the "System.Object[]" value to type CimInstance.' } }
$Recovered = $null
try {
    $Recovered = @(Get-SDNetworkInfo)
}
catch {
    $Falhas += ('Get-SDNetworkInfo nao usou a consulta alternativa: {0}' -f $_.Exception.Message)
}
if ($null -ne $Recovered -and ((ConvertTo-NetworkKey $Recovered) -join "`n") -ne ((ConvertTo-NetworkKey $Fallback) -join "`n")) {
    $Falhas += 'Com a fonte principal falhando, o resultado deveria ser o da consulta alternativa.'
}
foreach ($Row in @($Recovered)) {
    foreach ($Field in @('Interface', 'IPv4', 'Gateway', 'DNS')) {
        if ($Row.PSObject.Properties.Name -notcontains $Field) {
            $Falhas += "Consulta alternativa sem o campo $Field."
        }
    }
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) de resiliencia."
}

Write-Host 'PASSOU: todos os testes de resiliencia.' -ForegroundColor Green
