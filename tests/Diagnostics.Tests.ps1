#Requires -Version 5.1
<#
.SYNOPSIS
    Testes dos diagnosticos ampliados, do relatorio HTML, da retencao e da rotacao de logs.
.DESCRIPTION
    A logica de classificacao e testada com dados simulados (sem depender
    do estado da maquina). As consultas reais ao Windows sao somente leitura.
    Arquivos sao gravados apenas em pasta temporaria.
#>
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') {
    throw 'Execute este teste no Windows PowerShell 5.1.'
}

$Root = Split-Path -Parent $PSScriptRoot
$Modules = Join-Path $Root 'src\Modules'
Import-Module -Name (Join-Path $Root 'src\SouzasDesk.psd1') -Force -ErrorAction Stop

$Falhas = New-Object System.Collections.ArrayList
function Assert-SD {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) {
        [void]$Falhas.Add($Message)
    }
}

# Executa uma funcao interna (nao exportada) no escopo do proprio modulo.
function Invoke-SDInModule {
    param([string]$Name, [scriptblock]$Block, [object[]]$ArgumentList = @())
    $Module = Import-Module -Name (Join-Path $Modules ($Name + '.psm1')) -Force -PassThru -ErrorAction Stop
    return (& $Module $Block @ArgumentList)
}

$Temp = Join-Path $env:TEMP ('SD-Diagnostics-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $Temp -Force | Out-Null

try {
    Write-Host '[1/9] Armazenamento: alerta de pouco espaco...'
    $Low = Invoke-SDInModule 'StorageInfo' {
        ConvertTo-SDVolumeStatus -Disk ([pscustomobject]@{ DeviceID = 'C:'; FileSystem = 'NTFS'; Size = 100GB; FreeSpace = 5GB })
    }
    Assert-SD ($Low.Situacao -eq 'POUCO ESPACO') 'Volume com 5% livre deveria ter alerta.'
    Assert-SD ($Low.PercentLivre -eq 5) 'Percentual livre calculado errado.'
    $Ok = Invoke-SDInModule 'StorageInfo' {
        ConvertTo-SDVolumeStatus -Disk ([pscustomobject]@{ DeviceID = 'D:'; FileSystem = 'NTFS'; Size = 100GB; FreeSpace = 50GB })
    }
    Assert-SD ($Ok.Situacao -eq 'OK') 'Volume com 50% livre nao deveria ter alerta.'
    $Zero = Invoke-SDInModule 'StorageInfo' {
        ConvertTo-SDVolumeStatus -Disk ([pscustomobject]@{ DeviceID = 'E:'; FileSystem = ''; Size = 0; FreeSpace = 0 })
    }
    Assert-SD ($Zero.PercentLivre -eq 0) 'Volume de tamanho zero deve ser tratado sem divisao por zero.'

    Write-Host '[2/9] Servicos: classificacao...'
    $Stopped = Invoke-SDInModule 'ServiceInfo' {
        ConvertTo-SDServiceStatus -Service ([pscustomobject]@{ Name = 'Spooler'; DisplayName = 'x'; State = 'Stopped'; StartMode = 'Auto' })
    }
    Assert-SD ($Stopped.Situacao -eq 'ATENCAO') 'Servico automatico parado deveria ser ATENCAO.'
    $Manual = Invoke-SDInModule 'ServiceInfo' {
        ConvertTo-SDServiceStatus -Service ([pscustomobject]@{ Name = 'BITS'; DisplayName = 'x'; State = 'Stopped'; StartMode = 'Manual' })
    }
    Assert-SD ($Manual.Situacao -eq 'OK') 'Servico manual parado deveria ser OK.'
    $Disabled = Invoke-SDInModule 'ServiceInfo' {
        ConvertTo-SDServiceStatus -Service ([pscustomobject]@{ Name = 'X'; DisplayName = 'Nome X'; State = 'Stopped'; StartMode = 'Disabled' })
    }
    Assert-SD ($Disabled.Situacao -eq 'DESATIVADO') 'Servico desativado deveria ser DESATIVADO.'
    Assert-SD ($Disabled.Descricao -eq 'Nome X') 'Sem descricao, deve usar DisplayName.'

    Write-Host '[3/9] Impressoras e dispositivos: classificacao...'
    $Offline = Invoke-SDInModule 'PrinterInfo' {
        ConvertTo-SDPrinterStatus -Printer ([pscustomobject]@{ Name = 'P1'; PrinterStatus = 3; WorkOffline = $true; Default = $true; Network = $false })
    }
    Assert-SD ($Offline.Situacao -eq 'OFFLINE') 'Impressora WorkOffline deveria ser OFFLINE.'
    $Queue = Invoke-SDInModule 'PrinterInfo' {
        ConvertTo-SDPrinterStatus -Printer ([pscustomobject]@{ Name = 'P2'; PrinterStatus = 3; WorkOffline = $false }) -QueuedJobs 3
    }
    Assert-SD ($Queue.Situacao -eq 'FILA PARADA?') 'Fila com trabalhos e impressora ociosa deveria alertar.'
    Assert-SD ($Queue.NaFila -eq 3) 'Quantidade na fila incorreta.'
    $Device = Invoke-SDInModule 'DriverInfo' {
        ConvertTo-SDDeviceProblem -Device ([pscustomobject]@{ Name = ''; PNPClass = 'Net'; ConfigManagerErrorCode = 28 })
    }
    Assert-SD ($Device.Problema -eq 'Driver não instalado') 'Codigo 28 mal traduzido.'
    Assert-SD ($Device.Dispositivo -eq '(sem nome)') 'Dispositivo sem nome deveria ter texto padrao.'
    $Unknown = Invoke-SDInModule 'DriverInfo' {
        ConvertTo-SDDeviceProblem -Device ([pscustomobject]@{ Name = 'D'; PNPClass = ''; ConfigManagerErrorCode = 99 })
    }
    Assert-SD ($Unknown.Problema -eq 'Código 99') 'Codigo desconhecido deveria aparecer como numero.'

    Write-Host '[4/9] Eventos: resumo e limite de mensagem...'
    $Long = 'A' * 300 + "`r`nsegunda linha"
    $Entry = Invoke-SDInModule 'EventInfo' {
        param($Text)
        ConvertTo-SDEventEntry -EventRecord ([pscustomobject]@{
                Level = 1; Message = $Text; TimeCreated = (Get-Date); LogName = 'System'; ProviderName = 'Kernel-Power'; Id = 41
            })
    } -ArgumentList @($Long)
    Assert-SD ($Entry.Nivel -eq 'Critico') 'Nivel 1 deveria ser Critico.'
    Assert-SD ($Entry.Mensagem.Length -le 163 -and $Entry.Mensagem -notmatch 'segunda') 'Mensagem deveria ter so a 1a linha e ser truncada.'
    $Sample = @(
        [pscustomobject]@{ DataHora = '2026-01-01 10:00'; Log = 'System'; Nivel = 'Erro'; Origem = 'A'; Id = 1; Mensagem = 'usuario-secreto' },
        [pscustomobject]@{ DataHora = '2026-01-02 10:00'; Log = 'System'; Nivel = 'Erro'; Origem = 'A'; Id = 1; Mensagem = 'x' },
        [pscustomobject]@{ DataHora = '2026-01-01 09:00'; Log = 'System'; Nivel = 'Critico'; Origem = 'B'; Id = 41; Mensagem = 'y' }
    )
    $Grouped = @($Sample | Get-SDEventSummary)
    Assert-SD ($Grouped.Count -eq 2) 'Resumo deveria agrupar por origem e Id.'
    Assert-SD ($Grouped[0].Ocorrencias -eq 2 -and $Grouped[0].UltimaVez -eq '2026-01-02 10:00') 'Contagem ou ultima ocorrencia errada.'
    Assert-SD (-not ($Grouped[0].PSObject.Properties.Name -contains 'Mensagem')) 'Resumo de eventos nao pode conter mensagens.'

    Write-Host '[5/9] Conectividade: conclusoes...'
    function ConvertTo-StepList([string[]]$Values) {
        $Names = @('Adaptador', 'Gateway', 'DNS', 'Internet', 'HTTPS')
        for ($N = 0; $N -lt $Names.Count; $N++) {
            [pscustomobject]@{ Etapa = $Names[$N]; Resultado = $Values[$N] }
        }
    }
    $Cases = @(
        @{ Steps = (ConvertTo-StepList @('OK', 'OK', 'OK', 'OK', 'OK')); Expected = 'Conectividade OK' },
        @{ Steps = (ConvertTo-StepList @('FALHA', 'IGNORADO', 'FALHA', 'FALHA', 'IGNORADO')); Expected = 'Sem adaptador' },
        @{ Steps = (ConvertTo-StepList @('OK', 'FALHA', 'FALHA', 'FALHA', 'IGNORADO')); Expected = 'O roteador' },
        @{ Steps = (ConvertTo-StepList @('OK', 'OK', 'FALHA', 'OK', 'IGNORADO')); Expected = 'Há internet, mas o DNS' },
        @{ Steps = (ConvertTo-StepList @('OK', 'OK', 'OK', 'OK', 'FALHA')); Expected = 'Há internet (ICMP), mas o HTTPS' },
        @{ Steps = (ConvertTo-StepList @('OK', 'FALHA', 'OK', 'FALHA', 'OK')); Expected = 'Conectividade OK' },
        @{ Steps = (ConvertTo-StepList @('OK', 'OK', 'OK', 'FALHA', 'FALHA')); Expected = 'Rede local OK' }
    )
    foreach ($Case in $Cases) {
        $Verdict = Resolve-SDConnectivityVerdict -Step @($Case.Steps)
        Assert-SD $Verdict.StartsWith($Case.Expected, [StringComparison]::Ordinal) ("Conclusao inesperada: $Verdict")
    }
    foreach ($Bad in @('1.2.3.4', 'bad host', '')) {
        $Rejected = $false
        try { $null = Test-SDDnsResolution -Name $Bad } catch { $Rejected = $true }
        Assert-SD $Rejected "Test-SDDnsResolution deveria recusar: '$Bad'"
    }

    Write-Host '[6/9] Alertas e relatorio HTML com dados simulados...'
    $Summary = [pscustomobject][ordered]@{
        Projeto                 = 'Souzas Desk'
        Versao                  = Get-SDVersion
        GeradoEm                = (Get-Date).ToString('o')
        Sistema                 = [pscustomobject]@{ Sistema = 'Windows Teste'; HorasLigado = 200 }
        Conectividade           = [pscustomobject]@{ Etapas = @(); Conclusao = 'Rede local OK, mas sem acesso externo.' }
        Volumes                 = @([pscustomobject]@{ Unidade = 'C:'; PercentLivre = 5; LivreGB = 5; Situacao = 'POUCO ESPACO' })
        Discos                  = @([pscustomobject]@{ Disco = 'SSD'; Saude = 'Warning' })
        Servicos                = @([pscustomobject]@{ Servico = 'Spooler'; Descricao = 'Spooler'; Situacao = 'ATENCAO' })
        ServicosAutoParados     = 2
        Impressoras             = [pscustomobject]@{ Total = 2; Offline = 1; ComFilaParada = 1; TemPadrao = $true }
        DispositivosComProblema = @([pscustomobject]@{ Dispositivo = '<script>alert(1)</script>'; Codigo = 28 })
        Drivers                 = [pscustomobject]@{ Total = 10; SemAssinatura = 1 }
        DiasEventos             = 7
        Eventos                 = @([pscustomobject]@{ Nivel = 'Critico'; Origem = 'Kernel-Power'; Id = 41; Ocorrencias = 3 })
        Erros                   = @([pscustomobject]@{ Secao = 'Drivers'; Erro = 'simulado' })
        Alertas                 = @()
    }
    $Alerts = @(Get-SDDiagnosticAlert -Summary $Summary)
    $AlertText = @($Alerts | ForEach-Object { '{0} | {1} | {2}' -f $_.Area, $_.Mensagem, $_.Recomendacao })
    foreach ($Expected in @('reiniciar', 'Conectividade', 'Unidade C:', 'Disco SSD', 'Spooler', 'offline',
            'fila', 'Dispositivos', 'sem assinatura', '3 evento(s) crítico', '"Drivers"', 'operadora')) {
        Assert-SD (@($AlertText | Where-Object { $_.Contains($Expected) }).Count -gt 0) "Alerta ausente: $Expected"
    }
    foreach ($Alert in $Alerts) {
        Assert-SD (-not [string]::IsNullOrWhiteSpace($Alert.Recomendacao)) ('Alerta sem recomendacao: ' + $Alert.Mensagem)
        Assert-SD (-not [string]::IsNullOrWhiteSpace($Alert.Area)) ('Alerta sem area: ' + $Alert.Mensagem)
        Assert-SD (-not [string]::IsNullOrWhiteSpace($Alert.Codigo)) ('Alerta sem codigo: ' + $Alert.Mensagem)
    }
    $Clean = [pscustomobject]@{ Sistema = [pscustomobject]@{ HorasLigado = 1 }; Erros = @() }
    Assert-SD (@(Get-SDDiagnosticAlert -Summary $Clean).Count -eq 0) 'Resumo limpo nao deveria ter alertas.'

    $Summary.Alertas = $Alerts
    $HtmlPath = Export-SDHtmlReport -Summary $Summary -DataFolder $Temp -Technician 'Tecnico & <Cia>'
    Assert-SD (Test-Path -LiteralPath $HtmlPath -PathType Leaf) 'HTML nao foi criado.'
    Assert-SD ((Split-Path -Leaf (Split-Path -Parent $HtmlPath)) -eq 'reports') 'HTML deveria ficar em reports.'
    $Html = [System.IO.File]::ReadAllText($HtmlPath)
    Assert-SD ($Html -notmatch '<script') 'HTML contem <script> sem escape.'
    Assert-SD ($Html -match '&lt;script&gt;') 'Nome de dispositivo nao foi escapado.'
    Assert-SD ($Html -match 'Tecnico &amp; &lt;Cia&gt;') 'Nome do tecnico nao foi escapado.'
    Assert-SD ($Html -match 'By Souzas Dev') 'HTML sem a atribuicao By Souzas Dev.'
    Assert-SD ($Html -match 'SEM QUALQUER GARANTIA') 'HTML sem o aviso de garantia.'
    Assert-SD ($Html -match [regex]::Escape((Get-SDVersion))) 'HTML sem a versao.'
    Assert-SD ($Html -match "Content-Security-Policy") 'HTML sem Content-Security-Policy.'
    foreach ($Expected in @('Relatório de diagnóstico', 'Ponto de atenção', 'Recomendação', 'Detalhes técnicos', 'Pouco espaço', 'Atenção')) {
        Assert-SD $Html.Contains($Expected) "HTML sem o texto em portugues: $Expected"
    }
    foreach ($Raw in @('>POUCO ESPACO<', '>ATENCAO<', '>PercentLivre<', '>ComFilaParada<')) {
        Assert-SD (-not $Html.Contains($Raw)) "HTML exibe valor tecnico sem traducao: $Raw"
    }
    Assert-SD ($Html.IndexOf('Detalhes técnicos') -lt $Html.IndexOf('Eventos críticos')) 'Eventos deveriam ficar em Detalhes tecnicos.'
    $JsonCompanion = $HtmlPath.Replace('relatorio-', 'diagnostico-').Replace('.html', '.json')
    Assert-SD (Test-Path -LiteralPath $JsonCompanion -PathType Leaf) 'Diagnostico JSON nao foi gravado junto do HTML.'
    $Invalid = $false
    try { $null = Export-SDHtmlReport -Summary ([pscustomobject]@{ Sistema = 'x' }) -DataFolder $Temp } catch { $Invalid = $true }
    Assert-SD $Invalid 'Export-SDHtmlReport deveria recusar resumo invalido.'

    Write-Host '[7/9] Retencao de dados antigos...'
    $Data = Join-Path $Temp 'retencao'
    $Reports = Join-Path $Data 'reports'
    $Logs = Join-Path $Data 'logs'
    New-Item -ItemType Directory -Path $Reports, $Logs -Force | Out-Null
    $OldDate = (Get-Date).AddDays(-200)
    $Files = @{
        OldJson     = Join-Path $Reports 'relatorio-20250101-101010-001.json'
        OldHtml     = Join-Path $Reports 'relatorio-20250101-101010-002.html'
        NewJson     = Join-Path $Reports 'relatorio-20261201-101010-003.json'
        OldForeign  = Join-Path $Reports 'notas-do-cliente.txt'
        OldArchive  = Join-Path $Logs 'acoes-20250101-101010.csv'
        OldRepair   = Join-Path $Logs 'reparos-20250101-101010.csv'
        OldDiag     = Join-Path $Reports 'diagnostico-20250101-101010-004.json'
        OldCompany  = Join-Path $Reports 'empresa-clinica-x-20250101-101010-005.html'
        OldCurrent  = Join-Path $Logs 'acoes.csv'
        OldRepCurr  = Join-Path $Logs 'reparos.csv'
    }
    foreach ($Key in $Files.Keys) {
        Set-Content -LiteralPath $Files[$Key] -Value 'x'
        if ($Key.StartsWith('Old', [StringComparison]::Ordinal)) {
            (Get-Item -LiteralPath $Files[$Key]).LastWriteTime = $OldDate
        }
    }
    $Simulated = Clear-SDOldData -DataFolder $Data -RetentionDays 90 -WhatIf
    Assert-SD ($Simulated -eq 0 -and (Test-Path -LiteralPath $Files.OldJson)) '-WhatIf nao deveria remover arquivos.'
    Assert-SD ((Clear-SDOldData -DataFolder $Data -RetentionDays 0) -eq 0) 'RetentionDays 0 deveria desativar a limpeza.'
    $Removed = Clear-SDOldData -DataFolder $Data -RetentionDays 90 -Confirm:$false
    Assert-SD ($Removed -eq 6) "Esperado remover 6 arquivos, removidos: $Removed"
    foreach ($Key in @('OldJson', 'OldHtml', 'OldArchive', 'OldRepair', 'OldDiag', 'OldCompany')) {
        Assert-SD (-not (Test-Path -LiteralPath $Files[$Key])) "Arquivo antigo nao removido: $Key"
    }
    foreach ($Key in @('NewJson', 'OldForeign', 'OldCurrent', 'OldRepCurr')) {
        Assert-SD (Test-Path -LiteralPath $Files[$Key]) "Arquivo que deveria ficar foi removido: $Key"
    }
    Assert-SD ((Clear-SDOldData -DataFolder (Join-Path $Temp 'nao-existe')) -eq 0) 'Pasta inexistente deveria retornar 0.'

    Write-Host '[8/9] Rotacao do log de auditoria...'
    $AuditData = Join-Path $Temp 'auditoria'
    $AuditLogs = Join-Path $AuditData 'logs'
    New-Item -ItemType Directory -Path $AuditLogs -Force | Out-Null
    $Big = Join-Path $AuditLogs 'acoes.csv'
    $Stream = [System.IO.File]::Create($Big)
    try { $Stream.SetLength(1MB + 10) } finally { $Stream.Dispose() }
    Write-SDAuditEvent -Action 'TESTE' -Status 'OK' -DataFolder $AuditData
    $Archived = @(Get-ChildItem -LiteralPath $AuditLogs -Filter 'acoes-*.csv')
    Assert-SD ($Archived.Count -eq 1) 'Log grande deveria ser arquivado.'
    $NewLog = @(Get-Content -LiteralPath $Big -Encoding UTF8)
    Assert-SD ($NewLog.Count -eq 2 -and $NewLog[0] -eq 'DataHora,Acao,Status') 'Novo log deveria ter cabecalho e 1 registro.'
    foreach ($Code in @('CONECTIVIDADE', 'DNS', 'SERVICOS', 'IMPRESSORAS', 'DRIVERS', 'ARMAZENAMENTO', 'EVENTOS', 'RELATORIO_HTML', 'RELATORIO_EMPRESA')) {
        Write-SDAuditEvent -Action $Code -Status 'OK' -DataFolder $AuditData
    }
    Assert-SD (@(Get-Content -LiteralPath $Big -Encoding UTF8).Count -eq 11) 'Novos codigos de acao deveriam ser aceitos.'

    Write-Host '[9/9] Consultas reais ao Windows (somente leitura)...'
    Assert-SD (@(Get-SDStorageInfo).Count -ge 1) 'Nenhum volume local encontrado.'
    $Key = @(Get-SDServiceStatus)
    Assert-SD ($Key.Count -eq 13) "Esperados 13 servicos-chave, obtidos $($Key.Count)."
    $null = @(Get-SDServiceStatus -AutomaticStopped)
    $null = @(Get-SDPrinterInfo)
    $null = @(Get-SDDeviceProblem)
    $null = @(Get-SDDiskHealth)
    $null = @(Get-SDRecentEvent -Days 1 -MaxEvents 5)
    $Driver = Get-SDDriverSummary -OldestCount 2
    Assert-SD ($Driver.TotalDrivers -gt 0) 'Inventario de drivers vazio.'

    $Real = Get-SDDiagnosticSummary -SkipConnectivity -EventDays 1
    Assert-SD ($null -eq $Real.Conectividade) '-SkipConnectivity nao deveria testar a rede.'
    $RealPath = Export-SDHtmlReport -Summary $Real -DataFolder $Temp
    $RealHtml = [System.IO.File]::ReadAllText($RealPath)
    # O nome do autor aparece no aviso legal; por isso a busca e pelo computador.
    if (-not [string]::IsNullOrWhiteSpace($env:COMPUTERNAME)) {
        Assert-SD ($RealHtml -notmatch [regex]::Escape($env:COMPUTERNAME)) 'HTML real contem o nome do computador.'
    }
    foreach ($Ip in @(Get-SDNetworkInfo | ForEach-Object { $_.IPv4 -split ',\s*' } | Where-Object { $_ })) {
        Assert-SD ($RealHtml -notmatch [regex]::Escape(">$Ip<")) 'HTML real contem IP local.'
    }
}
finally {
    Remove-Item -LiteralPath $Temp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($Falhas.Count -gt 0) {
    $Falhas | ForEach-Object { Write-Warning $_ }
    throw "FALHOU: $($Falhas.Count) verificacao(oes) de diagnostico."
}

Write-Host 'PASSOU: diagnosticos ampliados, relatorio HTML, retencao e rotacao.' -ForegroundColor Green
