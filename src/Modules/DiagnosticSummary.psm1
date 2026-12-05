#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Reune todos os diagnosticos em um resumo seguro para relatorios.

.DESCRIPTION
    Cada secao roda isolada: a falha de uma nao impede as demais e fica
    registrada em Erros. O resumo nao contem IP, gateway, DNS, MAC,
    nome do computador, usuario, nomes de impressora nem mensagens de
    eventos (que podem conter esses dados).
#>

# Dependencias explicitas: cada modulo tem seu proprio escopo.
foreach ($ModuleName in @('AppInfo', 'SystemInfo', 'NetworkInfo', 'StorageInfo',
        'ServiceInfo', 'PrinterInfo', 'DriverInfo', 'EventInfo')) {
    Import-Module -Name (Join-Path $PSScriptRoot ($ModuleName + '.psm1')) -ErrorAction Stop
}

# Acima disso (em horas) recomenda reiniciar.
$script:LongUptimeHours = 168

# Recomendacao para cada conclusao do diagnostico de conectividade (pelo inicio do texto).
$script:ConnectivityAdvice = [ordered]@{
    'Sem adaptador'          = @{
        Codigo = 'CONECTIVIDADE_SEM_ADAPTADOR'
        Texto  = 'Verifique o cabo de rede ou o Wi-Fi e o driver do adaptador de rede.'
    }
    'O roteador'             = @{
        Codigo = 'CONECTIVIDADE_ROTEADOR'
        Texto  = 'Reinicie o roteador; se não resolver, confira os cabos e a configuração da rede local.'
    }
    'Há internet, mas o DNS' = @{
        Codigo = 'CONECTIVIDADE_SEM_DNS'
        Texto  = 'Ajuste os servidores DNS no roteador ou no adaptador de rede.'
    }
    'O DNS falhou'           = @{
        Codigo = 'CONECTIVIDADE_DNS_SEM_REDE'
        Texto  = 'Reinicie o roteador e, se o problema continuar, acione a operadora.'
    }
    'Há internet (ICMP)'     = @{
        Codigo = 'CONECTIVIDADE_HTTPS'
        Texto  = 'Verifique firewall, proxy ou antivírus que possam bloquear a navegação.'
    }
    'Rede local OK'          = @{
        Codigo = 'CONECTIVIDADE_REDE_LOCAL'
        Texto  = 'Acione a operadora ou verifique proxy e firewall.'
    }
}

function ConvertTo-SDAlert {
    # Funcao interna (nao exportada): monta um alerta com recomendacao.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Area,
        [Parameter(Mandatory = $true)][string]$Message,
        [Parameter(Mandatory = $true)][string]$Advice,
        [string]$Code = ''
    )

    [pscustomobject][ordered]@{
        Codigo       = $Code
        Area         = $Area
        Mensagem     = $Message
        Recomendacao = $Advice
    }
}

function Get-SDDiagnosticAlert {
    <#
    .SYNOPSIS
        Gera os alertas, com recomendacao, a partir de um resumo (logica pura).
    .DESCRIPTION
        Os textos tem acentos (sao exibidos no HTML). No console, use
        ConvertTo-SDPlainText para remove-los.
    .PARAMETER Summary
        Objeto retornado por Get-SDDiagnosticSummary.
    .OUTPUTS
        PSCustomObject (Codigo, Area, Mensagem, Recomendacao)
    .EXAMPLE
        Get-SDDiagnosticAlert -Summary $Resumo
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Summary
    )

    if ($null -ne $Summary.Sistema -and [double]$Summary.Sistema.HorasLigado -gt $script:LongUptimeHours) {
        ConvertTo-SDAlert -Code 'SISTEMA_UPTIME_ALTO' -Area 'Sistema' `
            -Message ('Computador ligado há {0} horas sem reiniciar.' -f $Summary.Sistema.HorasLigado) `
            -Advice 'Reinicie o computador: muitas lentidões e falhas de atualização se resolvem assim.'
    }

    if ($null -ne $Summary.Conectividade) {
        $Verdict = [string]$Summary.Conectividade.Conclusao
        if (-not $Verdict.StartsWith('Conectividade OK', [StringComparison]::Ordinal)) {
            $Code = 'CONECTIVIDADE_FALHA'
            $Advice = 'Repita o diagnóstico de conectividade depois de reiniciar o roteador.'
            foreach ($Prefix in $script:ConnectivityAdvice.Keys) {
                if ($Verdict.StartsWith($Prefix, [StringComparison]::Ordinal)) {
                    $Code = $script:ConnectivityAdvice[$Prefix].Codigo
                    $Advice = $script:ConnectivityAdvice[$Prefix].Texto
                    break
                }
            }
            ConvertTo-SDAlert -Code $Code -Area 'Conectividade' -Message $Verdict -Advice $Advice
        }
    }

    foreach ($Volume in @($Summary.Volumes)) {
        if ($null -ne $Volume -and $Volume.Situacao -ne 'OK') {
            ConvertTo-SDAlert -Code 'ARMAZENAMENTO_POUCO_ESPACO' -Area 'Armazenamento' `
                -Message ('Unidade {0} com apenas {1}% livre ({2} GB).' -f $Volume.Unidade, $Volume.PercentLivre, $Volume.LivreGB) `
                -Advice 'Libere espaço (arquivos temporários, downloads e lixeira) ou amplie o disco.'
        }
    }

    foreach ($Disk in @($Summary.Discos)) {
        if ($null -ne $Disk -and -not [string]::IsNullOrWhiteSpace($Disk.Saude) -and $Disk.Saude -ne 'Healthy') {
            ConvertTo-SDAlert -Code 'ARMAZENAMENTO_DISCO_SAUDE' -Area 'Armazenamento' `
                -Message ('Disco {0} com saúde "{1}".' -f $Disk.Disco, $Disk.Saude) `
                -Advice 'Faça backup imediatamente e avalie a troca do disco.'
        }
    }

    foreach ($Service in @($Summary.Servicos)) {
        if ($null -ne $Service -and $Service.Situacao -eq 'ATENCAO') {
            ConvertTo-SDAlert -Code 'SERVICOS_AUTO_PARADO' -Area 'Serviços' `
                -Message ('Serviço "{0}" ({1}) deveria iniciar automaticamente, mas está parado.' -f $Service.Descricao, $Service.Servico) `
                -Advice 'Inicie o serviço e verifique por que ele parou; se voltar a parar, avalie um reparo do Windows.'
        }
    }

    if ($null -ne $Summary.Impressoras -and [int]$Summary.Impressoras.Offline -gt 0) {
        ConvertTo-SDAlert -Code 'IMPRESSORAS_OFFLINE' -Area 'Impressoras' `
            -Message ('{0} impressora(s) offline.' -f $Summary.Impressoras.Offline) `
            -Advice 'Confira se a impressora está ligada e conectada e desmarque "Usar impressora offline" no Windows.'
    }
    if ($null -ne $Summary.Impressoras -and [int]$Summary.Impressoras.ComFilaParada -gt 0) {
        ConvertTo-SDAlert -Code 'IMPRESSORAS_FILA_PARADA' -Area 'Impressoras' `
            -Message ('{0} impressora(s) com trabalhos parados na fila.' -f $Summary.Impressoras.ComFilaParada) `
            -Advice 'Cancele os trabalhos travados e reinicie o spooler de impressão.'
    }

    foreach ($Device in @($Summary.DispositivosComProblema | Where-Object { $null -ne $_ } | Select-Object -First 5)) {
        ConvertTo-SDAlert -Code 'DISPOSITIVOS_PROBLEMA' -Area 'Dispositivos' `
            -Message ('{0}: {1}.' -f $Device.Dispositivo, $Device.Problema) `
            -Advice 'Reinstale ou atualize o driver pelo site do fabricante; se persistir, verifique o hardware.'
    }
    $Problems = @($Summary.DispositivosComProblema | Where-Object { $null -ne $_ })
    if ($Problems.Count -gt 5) {
        ConvertTo-SDAlert -Code 'DISPOSITIVOS_MAIS' -Area 'Dispositivos' `
            -Message ('Mais {0} dispositivo(s) com problema.' -f ($Problems.Count - 5)) `
            -Advice 'Veja a lista completa na seção Dispositivos com problema.'
    }

    if ($null -ne $Summary.Drivers -and [int]$Summary.Drivers.SemAssinatura -gt 0) {
        ConvertTo-SDAlert -Code 'DRIVERS_SEM_ASSINATURA' -Area 'Drivers' `
            -Message ('{0} driver(s) sem assinatura digital.' -f $Summary.Drivers.SemAssinatura) `
            -Advice 'Substitua por drivers assinados, obtidos no site do fabricante.'
    }

    $Critical = @($Summary.Eventos | Where-Object { $null -ne $_ -and $_.Nivel -eq 'Critico' })
    if ($Critical.Count -gt 0) {
        $Total = ($Critical | Measure-Object -Property Ocorrencias -Sum).Sum
        ConvertTo-SDAlert -Code 'EVENTOS_CRITICOS' -Area 'Eventos' `
            -Message ('{0} evento(s) crítico(s) nos últimos {1} dias.' -f $Total, $Summary.DiasEventos) `
            -Advice 'Verifique desligamentos forçados, quedas de energia ou falhas de hardware; avalie o uso de nobreak.'
    }

    foreach ($Failure in @($Summary.Erros)) {
        if ($null -ne $Failure) {
            ConvertTo-SDAlert -Code 'DIAGNOSTICO_ERRO' -Area 'Diagnóstico' `
                -Message ('A seção "{0}" não pôde ser consultada.' -f $Failure.Secao) `
                -Advice 'Repita o diagnóstico; se persistir, use a opção específica do menu para ver o erro.'
        }
    }
}

function Get-SDDiagnosticSummary {
    <#
    .SYNOPSIS
        Executa todos os diagnosticos de leitura e retorna um resumo sem dados pessoais.
    .PARAMETER EventDays
        Janela de eventos, em dias.
    .PARAMETER SkipConnectivity
        Nao executa o diagnostico de conectividade em etapas.
    .PARAMETER ShowProgress
        Exibe a barra de progresso.
    .PARAMETER Label
        Identificacao da maquina (ex.: Recepcao). Nao use o nome do computador.
    .PARAMETER Company
        Nome da empresa atendida.
    .EXAMPLE
        Get-SDDiagnosticSummary -Company 'Empresa X' -Label 'Recepcao'
    #>
    [CmdletBinding()]
    param(
        [ValidateRange(1, 90)]
        [int]$EventDays = 7,

        [switch]$SkipConnectivity,

        # Identificacao da maquina escolhida pelo tecnico (nao e o hostname).
        [ValidateLength(0, 40)]
        [string]$Label,

        # Nome da empresa atendida, usado no relatorio consolidado.
        [ValidateLength(0, 80)]
        [string]$Company,

        [switch]$ShowProgress
    )

    $Errors = New-Object System.Collections.ArrayList
    $Sections = @('Sistema', 'Conectividade', 'Armazenamento', 'Servicos',
        'Impressoras', 'Dispositivos', 'Drivers', 'Eventos')
    $State = @{ Index = 0 }

    $Invoke = {
        param([string]$Name, [scriptblock]$Block)

        $State.Index++
        if ($ShowProgress) {
            Write-Progress -Activity 'Souzas Desk - diagnostico completo' -Status $Name `
                -PercentComplete ([int](($State.Index / $Sections.Count) * 100))
        }
        try {
            return (& $Block)
        }
        catch {
            [void]$Errors.Add([pscustomobject][ordered]@{
                    Secao = $Name
                    Erro  = $_.Exception.Message
                })
            return $null
        }
    }

    $System = & $Invoke 'Sistema' { Get-SDSystemInfo }

    $Connectivity = $null
    if ($SkipConnectivity) {
        $State.Index++
    }
    else {
        $Connectivity = & $Invoke 'Conectividade' {
            $Check = Invoke-SDConnectivityCheck
            [pscustomobject][ordered]@{
                Etapas    = @($Check.Etapas | ForEach-Object {
                        [pscustomobject][ordered]@{ Etapa = $_.Etapa; Resultado = $_.Resultado }
                    })
                Conclusao = $Check.Conclusao
            }
        }
    }

    $Volumes = & $Invoke 'Armazenamento' { @(Get-SDStorageInfo) }
    $Disks = @()
    try {
        $Disks = @(Get-SDDiskHealth | Select-Object -Property Disco, Tipo, TamanhoGB, Saude)
    }
    catch {
        # Saude do disco e opcional: em alguns ambientes exige permissao extra.
        $Disks = @()
    }

    $Services = & $Invoke 'Servicos' {
        $Key = @(Get-SDServiceStatus)
        $Stopped = @(Get-SDServiceStatus -AutomaticStopped)
        [pscustomobject]@{ Key = $Key; StoppedCount = $Stopped.Count }
    }

    $Printers = & $Invoke 'Impressoras' {
        $List = @(Get-SDPrinterInfo)
        [pscustomobject][ordered]@{
            Total         = $List.Count
            Offline       = @($List | Where-Object { $_.Situacao -eq 'OFFLINE' }).Count
            ComFilaParada = @($List | Where-Object { $_.Situacao -eq 'FILA PARADA?' }).Count
            TemPadrao     = (@($List | Where-Object { $_.Padrao }).Count -gt 0)
        }
    }

    $Devices = & $Invoke 'Dispositivos' { @(Get-SDDeviceProblem) }

    $Drivers = & $Invoke 'Drivers' {
        $Driver = Get-SDDriverSummary -OldestCount 0
        [pscustomobject][ordered]@{
            Total         = $Driver.TotalDrivers
            SemAssinatura = $Driver.SemAssinatura
        }
    }

    $Events = & $Invoke 'Eventos' { @(Get-SDRecentEvent -Days $EventDays | Get-SDEventSummary) }

    if ($ShowProgress) {
        Write-Progress -Activity 'Souzas Desk - diagnostico completo' -Completed
    }

    $KeyServices = @()
    $StoppedCount = $null
    if ($null -ne $Services) {
        $KeyServices = @($Services.Key)
        $StoppedCount = $Services.StoppedCount
    }

    $Summary = [pscustomobject][ordered]@{
        Projeto                  = 'Souzas Desk'
        Empresa                  = ([string]$Company).Trim()
        Rotulo                   = ([string]$Label).Trim()
        Versao                   = Get-SDVersion
        GeradoEm                 = (Get-Date).ToString('o')
        Sistema                  = $System
        Conectividade            = $Connectivity
        Volumes                  = @($Volumes)
        Discos                   = @($Disks)
        Servicos                 = $KeyServices
        ServicosAutoParados      = $StoppedCount
        Impressoras              = $Printers
        DispositivosComProblema  = @($Devices)
        Drivers                  = $Drivers
        DiasEventos              = $EventDays
        Eventos                  = @($Events)
        Erros                    = @($Errors)
        Alertas                  = @()
    }

    $Summary.Alertas = @(Get-SDDiagnosticAlert -Summary $Summary)
    return $Summary
}

Export-ModuleMember -Function Get-SDDiagnosticSummary, Get-SDDiagnosticAlert
