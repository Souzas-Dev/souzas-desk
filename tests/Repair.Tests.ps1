#Requires -Version 5.1
<#
.SYNOPSIS
    Testes do assistente de reparo SEM alterar o Windows.
.DESCRIPTION
    Todas as acoes que alteram o sistema ($script:Runner do modulo Repair) sao
    substituidas por um gravador, e a checagem de administrador e simulada.
    Arquivos so sao apagados dentro de uma pasta temporaria do proprio teste.
#>
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Execute este teste no Windows PowerShell 5.1.'
}

$Root = Split-Path -Parent $PSScriptRoot
Import-Module -Name (Join-Path $Root 'src\SouzasDesk.psd1') -Force -ErrorAction Stop
$RepairModule = (Get-Module -Name SouzasDesk).NestedModules | Where-Object { $_.Name -eq 'Repair' }
if ($null -eq $RepairModule) {
    throw 'Modulo Repair nao encontrado no SouzasDesk.'
}

$Falhas = New-Object System.Collections.ArrayList
function Assert-SD {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        [void]$Falhas.Add($Message)
    }
}

# Substitui todas as acoes reais por gravadores. Nada no Windows e alterado.
& $RepairModule {
    $script:Calls = New-Object System.Collections.ArrayList
    $script:NativeExit = 0
    $script:FailStop = $false
    $script:RestoreWarning = $false
    $script:RestoreFail = $false
    $script:IsAdminForTest = $true
    $script:AdminCheck = { return $script:IsAdminForTest }
    $script:Runner = @{
        Native          = { param($FilePath, $ArgumentList) [void]$script:Calls.Add(('Native {0} {1}' -f $FilePath, ($ArgumentList -join ' '))); return $script:NativeExit }
        RemoveFile      = { param($Path) [void]$script:Calls.Add('RemoveFile'); Remove-Item -LiteralPath $Path -Force -ErrorAction Stop }
        ClearRecycleBin = { [void]$script:Calls.Add('ClearRecycleBin') }
        StopService     = { param($Name) [void]$script:Calls.Add("StopService $Name"); if ($script:FailStop) { throw 'falha simulada' } }
        StartService    = { param($Name) [void]$script:Calls.Add("StartService $Name") }
        ClearDnsCache   = { [void]$script:Calls.Add('ClearDnsCache') }
        DisableDevice   = { param($Id) [void]$script:Calls.Add("DisableDevice $Id") }
        EnableDevice    = { param($Id) [void]$script:Calls.Add("EnableDevice $Id") }
        RestorePoint    = {
            param($Description)
            [void]$script:Calls.Add(('RestorePoint: {0}' -f $Description))
            if ($script:RestoreFail) { throw 'Protecao do sistema desativada' }
            if ($script:RestoreWarning) { Write-Warning 'Ja existe um ponto de restauracao recente.' }
        }
    }
}

function Get-Call { & $RepairModule { @($script:Calls) } }
function Initialize-Call { & $RepairModule { $script:Calls.Clear(); $script:NativeExit = 0; $script:FailStop = $false; $script:RestoreWarning = $false; $script:RestoreFail = $false; $script:IsAdminForTest = $true } }
function Edit-TestAdmin([bool]$Value) { & $RepairModule { param($V) $script:IsAdminForTest = $V } $Value }
function Edit-TestNativeExit([int]$Value) { & $RepairModule { param($V) $script:NativeExit = $V } $Value }

$Temp = Join-Path $env:TEMP ('SD-Repair-' + [guid]::NewGuid().ToString('N'))
$Data = Join-Path $Temp 'dados'
New-Item -ItemType Directory -Path $Data -Force | Out-Null
$RepairLog = Join-Path $Data 'logs\reparos.csv'

try {
    Write-Host '[1/8] Catalogo de reparos...'
    $Catalog = @(Get-SDRepairCatalog)
    Assert-SD ($Catalog.Count -eq 8) "Esperados 8 reparos, obtidos $($Catalog.Count)."
    Assert-SD (@($Catalog | Select-Object -ExpandProperty Id -Unique).Count -eq $Catalog.Count) 'Ids de reparo repetidos.'
    foreach ($Item in $Catalog) {
        foreach ($Field in @('Id', 'Grupo', 'Nome', 'OQueFaz', 'Risco', 'Tempo')) {
            Assert-SD (-not [string]::IsNullOrWhiteSpace([string]$Item.$Field)) "Reparo $($Item.Id) sem $Field."
        }
        Assert-SD (@('Baixo', 'Médio', 'Alto') -contains $Item.Risco) "Risco invalido em $($Item.Id)."
    }
    $Reset = Get-SDRepairCatalog -Id 'RESET_REDE'
    Assert-SD ($Reset.Risco -eq 'Alto' -and $Reset.Reinicio -and $Reset.PontoRestauracao -and $Reset.RequerAdmin) 'RESET_REDE deveria ser alto risco, com reinicio, ponto de restauracao e admin.'
    Assert-SD (-not (Get-SDRepairCatalog -Id 'LIMPEZA_TEMP').RequerAdmin) 'A limpeza do usuario nao deveria exigir admin.'

    Write-Host '[2/8] Sugestoes a partir do diagnostico...'
    $Summary = [pscustomobject]@{ Alertas = @(
            [pscustomobject]@{ Area = 'Armazenamento'; Mensagem = 'Unidade C: com apenas 5% livre (5 GB).' },
            [pscustomobject]@{ Area = 'Armazenamento'; Mensagem = 'Disco SSD com saúde "Warning".' },
            [pscustomobject]@{ Area = 'Impressoras'; Mensagem = '1 impressora(s) com trabalhos parados na fila.' },
            [pscustomobject]@{ Area = 'Impressoras'; Mensagem = '1 impressora(s) offline.' },
            [pscustomobject]@{ Area = 'Conectividade'; Mensagem = 'O DNS falhou e a internet não respondeu: teste.' },
            [pscustomobject]@{ Area = 'Serviços'; Mensagem = 'Serviço parado.' },
            [pscustomobject]@{ Area = 'Dispositivos'; Mensagem = 'Audio: erro.' },
            [pscustomobject]@{ Area = 'Dispositivos'; Mensagem = 'Video: erro.' },
            [pscustomobject]@{ Area = 'Eventos'; Mensagem = '3 evento(s) crítico(s).' },
            'alerta antigo em texto'
        )
    }
    $Ids = @(Get-SDRepairSuggestion -Summary $Summary | ForEach-Object { $_.Id })
    foreach ($Expected in @('LIMPEZA_TEMP', 'FILA_IMPRESSAO', 'DNS_CACHE', 'RENOVAR_IP', 'INICIAR_SERVICO', 'REINICIAR_DISPOSITIVO', 'REPARO_SISTEMA')) {
        Assert-SD ($Ids -contains $Expected) "Sugestao ausente: $Expected"
    }
    Assert-SD ($Ids -notcontains 'RESET_REDE') 'RESET_REDE nao deveria ser sugerido para falha de DNS.'
    Assert-SD ($Ids.Count -eq @($Ids | Select-Object -Unique).Count) 'Sugestoes repetidas.'
    $Https = @(Get-SDRepairSuggestion -Summary ([pscustomobject]@{ Alertas = @([pscustomobject]@{ Area = 'Conectividade'; Mensagem = 'Há internet (ICMP), mas o HTTPS falhou.' }) }))
    Assert-SD ($Https.Count -eq 1 -and $Https[0].Id -eq 'RESET_REDE') 'HTTPS falhando deveria sugerir RESET_REDE.'
    Assert-SD (@(Get-SDRepairSuggestion -Summary ([pscustomobject]@{ Alertas = @() })).Count -eq 0) 'Sem alertas nao deveria haver sugestao.'
    $ByCode = @(Get-SDRepairSuggestion -Summary ([pscustomobject]@{
                Alertas = @([pscustomobject]@{ Codigo = 'IMPRESSORAS_FILA_PARADA'; Area = 'Outro'; Mensagem = 'Texto alterado' })
            }))
    Assert-SD ($ByCode.Count -eq 1 -and $ByCode[0].Id -eq 'FILA_IMPRESSAO') 'Sugestao deveria usar Codigo mesmo quando o texto mudar.'

    Write-Host '[3/8] Classes de dispositivo protegidas...'
    Assert-SD (Test-SDDeviceRepairAllowed -Class 'MEDIA') 'MEDIA deveria poder ser reiniciado.'
    foreach ($Blocked in @('DiskDrive', 'hdc', 'SCSIAdapter', 'System', 'Keyboard', 'Mouse', 'HIDClass', '')) {
        Assert-SD (-not (Test-SDDeviceRepairAllowed -Class $Blocked)) "Classe protegida liberada: '$Blocked'"
    }

    Write-Host '[4/8] Administrador obrigatorio...'
    Initialize-Call
    Edit-TestAdmin $false
    foreach ($Id in @('FILA_IMPRESSAO', 'DNS_CACHE', 'RENOVAR_IP', 'RESET_REDE', 'REPARO_SISTEMA')) {
        $Refused = $false
        try { $null = Invoke-SDRepair -Id $Id -DataFolder $Data } catch { $Refused = $true }
        Assert-SD $Refused "Reparo $Id deveria ser recusado sem administrador."
    }
    Assert-SD (@(Get-Call).Count -eq 0) 'Nenhuma acao deveria rodar sem administrador.'
    Assert-SD (-not (Test-Path -LiteralPath $RepairLog)) 'Reparo recusado nao deveria gerar registro.'
    $Point = Checkpoint-SDRestorePoint -Description 'teste'
    Assert-SD (-not $Point.Criado -and @(Get-Call).Count -eq 0) 'Ponto de restauracao sem admin nao deveria ser tentado.'

    Write-Host '[5/8] Simulacao (-WhatIf) nao executa nada...'
    Initialize-Call
    foreach ($Id in @('LIMPEZA_TEMP', 'FILA_IMPRESSAO', 'DNS_CACHE', 'RENOVAR_IP', 'RESET_REDE', 'REPARO_SISTEMA')) {
        $Result = Invoke-SDRepair -Id $Id -DataFolder $Data -IncludeRecycleBin -WhatIf 6>$null
        Assert-SD (@('SIMULADO', 'NADA A FAZER') -contains $Result.Resultado) "Simulacao de $Id retornou $($Result.Resultado)."
    }
    $Missing = Invoke-SDRepair -Id 'INICIAR_SERVICO' -Target 'SDServicoInexistente' -DataFolder $Data -WhatIf
    Assert-SD ($Missing.Resultado -eq 'FALHA') 'Servico inexistente deveria falhar sem executar.'
    $NoDevice = Invoke-SDRepair -Id 'REINICIAR_DISPOSITIVO' -Target 'SD\TESTE\INEXISTENTE' -DataFolder $Data -WhatIf
    Assert-SD ($NoDevice.Resultado -eq 'FALHA') 'Dispositivo inexistente deveria falhar sem executar.'
    $NoTarget = $false
    try { $null = Invoke-SDRepair -Id 'INICIAR_SERVICO' -DataFolder $Data -WhatIf } catch { $NoTarget = $true }
    Assert-SD $NoTarget 'INICIAR_SERVICO sem alvo deveria ser recusado.'
    Assert-SD (@(Get-Call).Count -eq 0) ('Simulacao executou acoes: ' + (@(Get-Call) -join '; '))
    $SimPoint = Checkpoint-SDRestorePoint -Description 'teste' -WhatIf
    Assert-SD (-not $SimPoint.Criado -and @(Get-Call).Count -eq 0) 'Simulacao nao deveria criar ponto de restauracao.'

    Write-Host '[6/8] Execucao com gravador: rede, sistema e registro...'
    Initialize-Call
    $Dns = Invoke-SDRepair -Id 'DNS_CACHE' -DataFolder $Data
    Assert-SD ($Dns.Resultado -eq 'OK' -and (Get-Call) -contains 'ClearDnsCache') 'DNS_CACHE deveria limpar o cache.'
    $Renew = Invoke-SDRepair -Id 'RENOVAR_IP' -DataFolder $Data
    Assert-SD ($Renew.Resultado -eq 'OK' -and (Get-Call) -contains 'Native ipconfig.exe /renew') 'RENOVAR_IP deveria chamar ipconfig /renew.'
    Edit-TestNativeExit 1
    $RenewFail = Invoke-SDRepair -Id 'RENOVAR_IP' -DataFolder $Data
    Assert-SD ($RenewFail.Resultado -eq 'FALHA') 'Codigo de saida diferente de 0 deveria ser FALHA.'
    Initialize-Call
    $Net = Invoke-SDRepair -Id 'RESET_REDE' -DataFolder $Data
    $NetCalls = @(Get-Call)
    Assert-SD ($Net.Resultado -eq 'OK' -and $Net.ReiniciarNecessario) 'RESET_REDE deveria pedir reinicio.'
    Assert-SD ($NetCalls.Count -eq 2 -and $NetCalls[0] -eq 'Native netsh.exe winsock reset' -and $NetCalls[1] -eq 'Native netsh.exe int ip reset') ('Comandos de RESET_REDE inesperados: ' + ($NetCalls -join '; '))
    Initialize-Call
    $System = Invoke-SDRepair -Id 'REPARO_SISTEMA' -DataFolder $Data
    $SysCalls = @(Get-Call)
    Assert-SD ($SysCalls.Count -eq 2 -and $SysCalls[0] -eq 'Native DISM.exe /Online /Cleanup-Image /RestoreHealth' -and $SysCalls[1] -eq 'Native sfc.exe /scannow') ('DISM deveria rodar antes do SFC: ' + ($SysCalls -join '; '))
    Assert-SD ($System.Resultado -eq 'OK') 'REPARO_SISTEMA com codigos 0 deveria ser OK.'
    $Log = @(Import-Csv -LiteralPath $RepairLog -Encoding UTF8)
    Assert-SD ($Log.Count -eq 5) "Esperados 5 registros em reparos.csv, obtidos $($Log.Count)."
    Assert-SD (@($Log | Where-Object { $_.Reparo -eq 'RESET_REDE' -and $_.Resultado -eq 'OK' }).Count -eq 1) 'Registro de RESET_REDE ausente.'
    Assert-SD ((Get-Content -LiteralPath $RepairLog -TotalCount 1) -match 'DataHora.*Reparo.*Alvo.*Resultado.*Detalhe') 'Cabecalho de reparos.csv inesperado.'

    $RotData = Join-Path $Temp 'rotacao-reparo'
    $RotLogs = Join-Path $RotData 'logs'
    New-Item -ItemType Directory -Path $RotLogs -Force | Out-Null
    $BigRepair = Join-Path $RotLogs 'reparos.csv'
    $Stream = [System.IO.File]::Create($BigRepair)
    try { $Stream.SetLength(1MB + 10) } finally { $Stream.Dispose() }
    Write-SDRepairLog -Result ([pscustomobject]@{ Reparo = 'DNS_CACHE'; Alvo = ''; Resultado = 'OK'; Detalhe = 'ok' }) -DataFolder $RotData
    Assert-SD (@(Get-ChildItem -LiteralPath $RotLogs -Filter 'reparos-*.csv').Count -eq 1) 'reparos.csv grande deveria ser arquivado.'
    Assert-SD (@(Import-Csv -LiteralPath $BigRepair -Encoding UTF8).Count -eq 1) 'Novo reparos.csv deveria conter o registro pos-rotacao.'

    Write-Host '[7/8] Fila de impressao e limpeza em pasta de teste...'
    Initialize-Call
    $Spool = Join-Path $Temp 'spool'
    New-Item -ItemType Directory -Path $Spool -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $Spool '00001.SPL') -Value 'x'
    Set-Content -LiteralPath (Join-Path $Spool '00001.SHD') -Value 'x'
    $Queue = Reset-SDPrintQueue -SpoolFolder $Spool
    $QCalls = @(Get-Call)
    Assert-SD ($Queue.Resultado -eq 'OK' -and $QCalls[0] -eq 'StopService Spooler' -and $QCalls[-1] -eq 'StartService Spooler') ('Ordem do spooler inesperada: ' + ($QCalls -join '; '))
    Assert-SD (@(Get-ChildItem -LiteralPath $Spool).Count -eq 0) 'Arquivos da fila deveriam ser apagados.'
    Initialize-Call
    & $RepairModule { $script:FailStop = $true }
    $Thrown = $false
    try { $null = Reset-SDPrintQueue -SpoolFolder $Spool } catch { $Thrown = $true }
    Assert-SD ($Thrown -and (Get-Call) -contains 'StartService Spooler') 'O spooler deveria ser iniciado mesmo se a parada falhar.'

    Initialize-Call
    & $RepairModule {
        $script:FailStop = $true
        $script:Runner.StartService = { param($Name) [void]$script:Calls.Add("StartService $Name"); throw 'falha secundaria start' }
    }
    $OriginalErr = ''
    try { $null = Reset-SDPrintQueue -SpoolFolder $Spool } catch { $OriginalErr = $_.Exception.Message }
    Assert-SD ($OriginalErr -eq 'falha simulada') "Falha secundaria no finally mascarou o erro original: '$OriginalErr'"
    & $RepairModule {
        $script:Runner.StartService = { param($Name) [void]$script:Calls.Add("StartService $Name") }
    }

    Initialize-Call
    $TempFolder = Join-Path $Temp 'temporarios'
    New-Item -ItemType Directory -Path (Join-Path $TempFolder 'sub') -Force | Out-Null
    $Old = Join-Path $TempFolder 'sub\velho.tmp'
    $New = Join-Path $TempFolder 'novo.tmp'
    Set-Content -LiteralPath $Old -Value ('x' * 1000)
    Set-Content -LiteralPath $New -Value 'x'
    (Get-Item -LiteralPath $Old).LastWriteTime = (Get-Date).AddDays(-3)
    $Simulated = Clear-SDTempFile -Path $TempFolder -WhatIf 6>$null
    Assert-SD ($Simulated.Resultado -eq 'SIMULADO' -and (Test-Path -LiteralPath $Old)) 'Simulacao da limpeza nao deveria apagar.'
    $Clean = Clear-SDTempFile -Path $TempFolder -IncludeRecycleBin
    Assert-SD ($Clean.Resultado -eq 'OK') 'Limpeza deveria ser OK.'
    Assert-SD (-not (Test-Path -LiteralPath $Old)) 'Arquivo antigo deveria ser apagado.'
    Assert-SD (Test-Path -LiteralPath $New) 'Arquivo recente nao deveria ser apagado.'
    Assert-SD ((Get-Call) -contains 'ClearRecycleBin') 'Lixeira deveria ser esvaziada quando pedido.'
    Initialize-Call
    $Nothing = Clear-SDTempFile -Path $TempFolder
    Assert-SD ($Nothing.Resultado -eq 'NADA A FAZER' -and (Get-Call) -notcontains 'ClearRecycleBin') 'Sem pedido, a Lixeira nao deveria ser tocada.'

    Write-Host '[8/8] Ponto de restauracao...'
    Initialize-Call
    $Created = Checkpoint-SDRestorePoint -Description 'Souzas Desk - teste'
    Assert-SD ($Created.Criado -and (Get-Call) -contains 'RestorePoint: Souzas Desk - teste') 'Ponto de restauracao deveria ser criado com a descricao.'
    Initialize-Call
    & $RepairModule { $script:RestoreWarning = $true }
    $Recent = Checkpoint-SDRestorePoint -Description 'teste'
    Assert-SD ($Recent.Criado -and $Recent.Detalhe.Contains('24 horas')) 'Aviso de ponto recente deveria ser tratado como ponto existente.'
    Initialize-Call
    & $RepairModule { $script:RestoreFail = $true }
    $Fail = Checkpoint-SDRestorePoint -Description 'teste'
    Assert-SD (-not $Fail.Criado -and $Fail.Detalhe.Contains('Proteção do Sistema')) 'Falha do ponto de restauracao deveria ser informada.'
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) do assistente de reparo."
}

Write-Host 'PASSOU: assistente de reparo (sem alterar o Windows).' -ForegroundColor Green
