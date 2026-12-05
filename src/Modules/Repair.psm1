#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Assistente de reparo controlado: corrige problemas apontados pelo diagnostico.

.DESCRIPTION
    ESTE E O UNICO MODULO QUE ALTERA O WINDOWS. Regras:
      - Toda funcao de reparo suporta -WhatIf (ShouldProcess).
      - Toda acao que altera o sistema passa por $script:Runner. Os testes
        substituem o Runner por um gravador, entao nem a CI nem os testes
        locais alteram a maquina.
      - Reparos que exigem administrador recusam rodar sem elevacao.
      - Cada execucao real e registrada em logs\reparos.csv.
    A confirmacao do usuario e o ponto de restauracao sao conduzidos pelo menu
    (opcao 14), que mostra a simulacao antes de pedir "SIM".
#>

Import-Module -Name (Join-Path $PSScriptRoot 'AppInfo.psm1') -ErrorAction Stop

# Acoes que alteram o sistema. Substituidas nos testes (ver tests\Repair.Tests.ps1).
$script:Runner = @{
    Native          = {
        param([string]$FilePath, [string[]]$ArgumentList)
        # Start-Process mantem a saida no console (SFC/DISM escrevem em UTF-16,
        # que vira lixo se passar pelo pipeline do PS 5.1).
        $Process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -NoNewWindow -Wait -PassThru
        return $Process.ExitCode
    }
    RemoveFile      = { param([string]$Path) Remove-Item -LiteralPath $Path -Force -ErrorAction Stop }
    ClearRecycleBin = { Clear-RecycleBin -Force -ErrorAction Stop }
    StopService     = { param([string]$Name) Stop-Service -Name $Name -Force -ErrorAction Stop }
    StartService    = { param([string]$Name) Start-Service -Name $Name -ErrorAction Stop }
    ClearDnsCache   = { Clear-DnsClientCache -ErrorAction Stop }
    DisableDevice   = { param([string]$InstanceId) Disable-PnpDevice -InstanceId $InstanceId -Confirm:$false -ErrorAction Stop }
    EnableDevice    = { param([string]$InstanceId) Enable-PnpDevice -InstanceId $InstanceId -Confirm:$false -ErrorAction Stop }
    RestorePoint    = { param([string]$Description) Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop }
}

$script:AdminCheck = {
    $Identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $Principal = New-Object System.Security.Principal.WindowsPrincipal($Identity)
    return $Principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Classes de dispositivo que nunca sao reiniciadas pelo assistente:
# armazenamento, sistema e entrada (o usuario perderia teclado/mouse ou o disco).
$script:BlockedDeviceClasses = @('DiskDrive', 'HDC', 'SCSIAdapter', 'Volume', 'VolumeSnapshot',
    'System', 'Processor', 'Computer', 'Keyboard', 'Mouse', 'HIDClass', 'SoftwareDevice')

$script:Catalog = @(
    [pscustomobject][ordered]@{
        Id = 'LIMPEZA_TEMP'; Grupo = 'Limpeza'; Nome = 'Limpar arquivos temporários'
        OQueFaz = 'Apaga arquivos temporários com mais de 24 horas (do usuário e, como administrador, do Windows). Arquivos em uso são ignorados. A Lixeira só é esvaziada se você pedir.'
        Risco = 'Baixo'; RequerAdmin = $false; PontoRestauracao = $false; Reinicio = $false; Tempo = 'Até 2 minutos'
    },
    [pscustomobject][ordered]@{
        Id = 'FILA_IMPRESSAO'; Grupo = 'Impressão'; Nome = 'Destravar a fila de impressão'
        OQueFaz = 'Para o spooler de impressão, apaga os trabalhos travados na fila e inicia o spooler de novo. Trabalhos que estavam na fila precisam ser reenviados.'
        Risco = 'Baixo'; RequerAdmin = $true; PontoRestauracao = $false; Reinicio = $false; Tempo = 'Menos de 1 minuto'
    },
    [pscustomobject][ordered]@{
        Id = 'DNS_CACHE'; Grupo = 'Rede'; Nome = 'Limpar o cache DNS'
        OQueFaz = 'Apaga os endereços de sites guardados pelo Windows, para que sejam consultados de novo.'
        Risco = 'Baixo'; RequerAdmin = $true; PontoRestauracao = $false; Reinicio = $false; Tempo = 'Segundos'
    },
    [pscustomobject][ordered]@{
        Id = 'RENOVAR_IP'; Grupo = 'Rede'; Nome = 'Renovar o endereço IP (DHCP)'
        OQueFaz = 'Pede ao roteador um novo endereço IP (ipconfig /renew). A conexão pode cair por alguns segundos e derrubar acesso remoto.'
        Risco = 'Baixo'; RequerAdmin = $true; PontoRestauracao = $false; Reinicio = $false; Tempo = 'Até 1 minuto'
    },
    [pscustomobject][ordered]@{
        Id = 'RESET_REDE'; Grupo = 'Rede'; Nome = 'Redefinir Winsock e TCP/IP'
        OQueFaz = 'Executa netsh winsock reset e netsh int ip reset. Pode apagar IP fixo, proxy e outras configurações manuais de rede. Exige reiniciar o computador.'
        Risco = 'Alto'; RequerAdmin = $true; PontoRestauracao = $true; Reinicio = $true; Tempo = 'Segundos + reinício'
    },
    [pscustomobject][ordered]@{
        Id = 'INICIAR_SERVICO'; Grupo = 'Serviços'; Nome = 'Iniciar serviço automático parado'
        OQueFaz = 'Inicia um serviço configurado para iniciar automaticamente que está parado.'
        Risco = 'Médio'; RequerAdmin = $true; PontoRestauracao = $false; Reinicio = $false; Tempo = 'Segundos'
    },
    [pscustomobject][ordered]@{
        Id = 'REINICIAR_DISPOSITIVO'; Grupo = 'Dispositivos'; Nome = 'Reiniciar dispositivo com erro'
        OQueFaz = 'Desativa e reativa um dispositivo que está com erro no Gerenciador de Dispositivos. Discos, controladoras, teclado, mouse e dispositivos do sistema nunca são reiniciados.'
        Risco = 'Médio'; RequerAdmin = $true; PontoRestauracao = $true; Reinicio = $false; Tempo = 'Segundos'
    },
    [pscustomobject][ordered]@{
        Id = 'REPARO_SISTEMA'; Grupo = 'Sistema'; Nome = 'Reparar arquivos do Windows (DISM + SFC)'
        OQueFaz = 'Executa DISM /Online /Cleanup-Image /RestoreHealth (usa a internet) e depois SFC /scannow. Não feche a janela durante o processo.'
        Risco = 'Médio'; RequerAdmin = $true; PontoRestauracao = $true; Reinicio = $false; Tempo = '15 a 60 minutos'
    }
)

function ConvertTo-SDRepairResult {
    # Funcao interna (nao exportada): monta o objeto de resultado padrao.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][ValidateSet('OK', 'FALHA', 'SIMULADO', 'NADA A FAZER')][string]$Status,
        [string]$Target = '',
        [string]$Detail = '',
        [bool]$Restart = $false
    )

    [pscustomobject][ordered]@{
        Reparo               = $Id
        Alvo                 = $Target
        Resultado            = $Status
        Detalhe              = $Detail
        ReiniciarNecessario  = $Restart
    }
}

function Test-SDAdministrator {
    <#
    .SYNOPSIS
        Indica se a sessao atual tem privilegio de administrador.
    .OUTPUTS
        System.Boolean
    .EXAMPLE
        Test-SDAdministrator
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    return [bool](& $script:AdminCheck)
}

function Get-SDRepairCatalog {
    <#
    .SYNOPSIS
        Lista os reparos disponiveis, com risco, necessidade de administrador e reinicio.
    .PARAMETER Id
        Retorna apenas o reparo indicado.
    .EXAMPLE
        Get-SDRepairCatalog | Format-Table Id, Nome, Risco
    #>
    [CmdletBinding()]
    param([string]$Id)

    foreach ($Item in $script:Catalog) {
        if ([string]::IsNullOrWhiteSpace($Id) -or $Item.Id -eq $Id) {
            $Item
        }
    }
}

# Tamanho maximo de logs\reparos.csv antes da rotacao (alinhado a Audit.psm1).
$script:MaxRepairLogBytes = 1MB

# Mapeamento estruturado de codigo de alerta (Get-SDDiagnosticAlert) para reparo(s).
$script:AlertRepairMap = @{
    'ARMAZENAMENTO_POUCO_ESPACO' = @('LIMPEZA_TEMP')
    'IMPRESSORAS_FILA_PARADA'    = @('FILA_IMPRESSAO')
    'CONECTIVIDADE_SEM_DNS'      = @('DNS_CACHE')
    'CONECTIVIDADE_REDE_LOCAL'   = @('DNS_CACHE')
    'CONECTIVIDADE_DNS_SEM_REDE' = @('DNS_CACHE', 'RENOVAR_IP')
    'CONECTIVIDADE_ROTEADOR'     = @('RENOVAR_IP')
    'CONECTIVIDADE_HTTPS'        = @('RESET_REDE')
    'SERVICOS_AUTO_PARADO'       = @('INICIAR_SERVICO')
    'DISPOSITIVOS_PROBLEMA'      = @('REINICIAR_DISPOSITIVO')
    'DISPOSITIVOS_MAIS'          = @('REINICIAR_DISPOSITIVO')
    'EVENTOS_CRITICOS'           = @('REPARO_SISTEMA')
}

function Get-SDRepairSuggestion {
    <#
    .SYNOPSIS
        Sugere reparos a partir dos pontos de atencao de um diagnostico (logica pura).
    .PARAMETER Summary
        Objeto retornado por Get-SDDiagnosticSummary.
    .OUTPUTS
        PSCustomObject (Id, Motivo)
    .EXAMPLE
        Get-SDRepairSuggestion -Summary (Get-SDDiagnosticSummary)
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][psobject]$Summary)

    $Seen = @{}
    $Suggest = {
        param([string]$RepairId, [string]$Reason)
        if (-not $Seen.ContainsKey($RepairId)) {
            $Seen[$RepairId] = $true
            [pscustomobject][ordered]@{ Id = $RepairId; Motivo = $Reason }
        }
    }

    foreach ($Alert in @($Summary.Alertas | Where-Object { $null -ne $_ -and -not ($_ -is [string]) })) {
        $Message = [string]$Alert.Mensagem
        $Code = ''
        if ($null -ne $Alert.PSObject.Properties['Codigo']) {
            $Code = [string]$Alert.Codigo
        }
        if (-not [string]::IsNullOrWhiteSpace($Code)) {
            if ($script:AlertRepairMap.ContainsKey($Code)) {
                foreach ($RepairId in $script:AlertRepairMap[$Code]) {
                    & $Suggest $RepairId $Message
                }
            }
            continue
        }

        # Fallback por area/texto para resumos antigos ou simulacoes sem Codigo.
        switch ([string]$Alert.Area) {
            'Armazenamento' {
                if ($Message.StartsWith('Unidade', [StringComparison]::Ordinal)) {
                    & $Suggest 'LIMPEZA_TEMP' $Message
                }
            }
            'Impressoras' {
                if ($Message.Contains('fila')) {
                    & $Suggest 'FILA_IMPRESSAO' $Message
                }
            }
            'Conectividade' {
                if ($Message.StartsWith('Há internet, mas o DNS', [StringComparison]::Ordinal) -or
                    $Message.StartsWith('Rede local OK', [StringComparison]::Ordinal)) {
                    & $Suggest 'DNS_CACHE' $Message
                }
                elseif ($Message.StartsWith('O DNS falhou', [StringComparison]::Ordinal)) {
                    & $Suggest 'DNS_CACHE' $Message
                    & $Suggest 'RENOVAR_IP' $Message
                }
                elseif ($Message.StartsWith('O roteador', [StringComparison]::Ordinal)) {
                    & $Suggest 'RENOVAR_IP' $Message
                }
                elseif ($Message.StartsWith('Há internet (ICMP)', [StringComparison]::Ordinal)) {
                    & $Suggest 'RESET_REDE' $Message
                }
            }
            'Serviços' { & $Suggest 'INICIAR_SERVICO' $Message }
            'Dispositivos' { & $Suggest 'REINICIAR_DISPOSITIVO' $Message }
            'Eventos' { & $Suggest 'REPARO_SISTEMA' $Message }
        }
    }
}

function Get-SDRepairableService {
    <#
    .SYNOPSIS
        Lista os servicos automaticos parados que o assistente pode iniciar.
    .EXAMPLE
        Get-SDRepairableService
    #>
    [CmdletBinding()]
    param()

    $Services = @(Get-CimInstance -ClassName Win32_Service `
            -Filter "StartMode = 'Auto' AND State <> 'Running'" -ErrorAction Stop)
    foreach ($Service in ($Services | Sort-Object -Property Name)) {
        [pscustomobject][ordered]@{
            Servico   = [string]$Service.Name
            Descricao = [string]$Service.DisplayName
            Estado    = [string]$Service.State
        }
    }
}

function Test-SDDeviceRepairAllowed {
    <#
    .SYNOPSIS
        Indica se a classe de dispositivo pode ser reiniciada pelo assistente (logica pura).
    .EXAMPLE
        Test-SDDeviceRepairAllowed -Class 'MEDIA'
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param([AllowEmptyString()][string]$Class)

    if ([string]::IsNullOrWhiteSpace($Class)) {
        return $false
    }
    foreach ($Blocked in $script:BlockedDeviceClasses) {
        if ([string]::Equals($Class, $Blocked, [StringComparison]::OrdinalIgnoreCase)) {
            return $false
        }
    }
    return $true
}

function Get-SDRepairableDevice {
    <#
    .SYNOPSIS
        Lista dispositivos com erro que o assistente pode reiniciar.
    .DESCRIPTION
        O InstanceId identifica o hardware e pode conter numero de serie:
        aparece so no console, nunca em relatorios.
    .EXAMPLE
        Get-SDRepairableDevice
    #>
    [CmdletBinding()]
    param()

    $Devices = @(Get-CimInstance -ClassName Win32_PnPEntity `
            -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)
    foreach ($Device in $Devices) {
        $Code = [int]$Device.ConfigManagerErrorCode
        # 45 = desconectado; 22 = desativado pelo usuario (nao e falha a corrigir).
        if ($Code -eq 45 -or $Code -eq 22) {
            continue
        }
        if (Test-SDDeviceRepairAllowed -Class ([string]$Device.PNPClass)) {
            [pscustomobject][ordered]@{
                Dispositivo = [string]$Device.Name
                Classe      = [string]$Device.PNPClass
                Codigo      = $Code
                InstanceId  = [string]$Device.PNPDeviceID
            }
        }
    }
}

function Get-SDStaticIpInterface {
    <#
    .SYNOPSIS
        Lista interfaces conectadas com IPv4 fixo (sem DHCP), afetadas pela redefinicao de rede.
    .EXAMPLE
        Get-SDStaticIpInterface
    #>
    [CmdletBinding()]
    param()

    # So adaptadores fisicos: os virtuais (Hyper-V, WSL, VPN) sao fixos por natureza.
    $Physical = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.Name })
    @(Get-NetIPInterface -AddressFamily IPv4 -ErrorAction Stop |
            Where-Object { $_.Dhcp -eq 'Disabled' -and $_.ConnectionState -eq 'Connected' -and
                $Physical -contains [string]$_.InterfaceAlias } |
            ForEach-Object { [string]$_.InterfaceAlias })
}

function Checkpoint-SDRestorePoint {
    <#
    .SYNOPSIS
        Cria um ponto de restauracao do Windows antes de um reparo.
    .DESCRIPTION
        Exige administrador e a Protecao do Sistema ativa. O Windows cria no
        maximo um ponto a cada 24 horas; nesse caso o ponto recente vale.
    .OUTPUTS
        PSCustomObject (Criado, Detalhe)
    .EXAMPLE
        Checkpoint-SDRestorePoint -Description 'Souzas Desk - antes do reparo'
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][ValidateLength(1, 200)][string]$Description)

    if (-not (Test-SDAdministrator)) {
        return [pscustomobject]@{ Criado = $false; Detalhe = 'Sem privilégio de administrador.' }
    }
    if (-not $PSCmdlet.ShouldProcess('Windows', 'Criar ponto de restauracao')) {
        return [pscustomobject]@{ Criado = $false; Detalhe = 'Simulação: nenhum ponto criado.' }
    }

    $Warnings = @()
    try {
        # 3>&1: os avisos (ex.: limite de um ponto a cada 24 h) viram saida para serem lidos.
        $Warnings = @(& $script:Runner.RestorePoint $Description 3>&1 |
                Where-Object { $_ -is [System.Management.Automation.WarningRecord] })
    }
    catch {
        return [pscustomobject]@{
            Criado  = $false
            Detalhe = ('Não foi possível criar o ponto de restauração: {0} Verifique se a Proteção do Sistema está ativa.' -f $_.Exception.Message)
        }
    }
    if (@($Warnings).Count -gt 0) {
        return [pscustomobject]@{ Criado = $true; Detalhe = 'Já existe um ponto de restauração das últimas 24 horas; ele será usado.' }
    }
    return [pscustomobject]@{ Criado = $true; Detalhe = 'Ponto de restauração criado.' }
}

function Clear-SDTempFile {
    <#
    .SYNOPSIS
        Apaga arquivos temporarios antigos e, opcionalmente, esvazia a Lixeira.
    .PARAMETER Path
        Pastas a limpar. Padrao: %TEMP% e, como administrador, %SystemRoot%\Temp.
    .PARAMETER OlderThanHours
        Idade minima dos arquivos removidos.
    .PARAMETER IncludeRecycleBin
        Esvazia a Lixeira (os arquivos nao poderao ser recuperados).
    .EXAMPLE
        Clear-SDTempFile -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [string[]]$Path,
        [ValidateRange(1, 8760)][int]$OlderThanHours = 24,
        [switch]$IncludeRecycleBin
    )

    if ($null -eq $Path -or $Path.Count -eq 0) {
        $Path = @($env:TEMP)
        if (Test-SDAdministrator) {
            $Path += (Join-Path $env:SystemRoot 'Temp')
        }
    }

    $Limit = (Get-Date).AddHours(-$OlderThanHours)
    $Removed = 0
    $Failed = 0
    $Bytes = [long]0
    $Simulated = $false

    foreach ($Folder in $Path) {
        if ([string]::IsNullOrWhiteSpace($Folder) -or -not (Test-Path -LiteralPath $Folder -PathType Container)) {
            continue
        }
        $Files = @(Get-ChildItem -LiteralPath $Folder -Recurse -File -Force -ErrorAction SilentlyContinue |
                Where-Object { $_.LastWriteTime -lt $Limit })
        if ($Files.Count -eq 0) {
            continue
        }
        $Size = [long](($Files | Measure-Object -Property Length -Sum).Sum)
        # Texto da simulacao (-WhatIf) aparece no console: sem acentos.
        $Action = 'Apagar {0} arquivo(s) temporario(s), {1:N1} MB' -f $Files.Count, ($Size / 1MB)
        if (-not $PSCmdlet.ShouldProcess($Folder, $Action)) {
            $Simulated = $true
            continue
        }
        foreach ($File in $Files) {
            try {
                & $script:Runner.RemoveFile $File.FullName
                $Removed++
                $Bytes += $File.Length
            }
            catch {
                # Arquivo em uso ou protegido: ignorado de proposito.
                $Failed++
            }
        }
    }

    $RecycleDetail = ''
    if ($IncludeRecycleBin) {
        if ($PSCmdlet.ShouldProcess('Lixeira', 'Esvaziar (sem recuperacao)')) {
            try {
                & $script:Runner.ClearRecycleBin
                $RecycleDetail = ' Lixeira esvaziada.'
            }
            catch {
                $RecycleDetail = ' Lixeira não esvaziada (talvez já estivesse vazia).'
            }
        }
        else {
            $Simulated = $true
        }
    }

    if ($Simulated -and $Removed -eq 0) {
        return ConvertTo-SDRepairResult -Id 'LIMPEZA_TEMP' -Status 'SIMULADO' -Detail 'Simulação: nenhum arquivo apagado.'
    }
    if ($Removed -eq 0 -and [string]::IsNullOrEmpty($RecycleDetail)) {
        return ConvertTo-SDRepairResult -Id 'LIMPEZA_TEMP' -Status 'NADA A FAZER' -Detail 'Nenhum arquivo temporário antigo encontrado.'
    }
    $Detail = '{0} arquivo(s) apagado(s), {1:N1} MB liberados; {2} em uso ignorado(s).{3}' -f $Removed, ($Bytes / 1MB), $Failed, $RecycleDetail
    return ConvertTo-SDRepairResult -Id 'LIMPEZA_TEMP' -Status 'OK' -Detail $Detail
}

function Reset-SDPrintQueue {
    <#
    .SYNOPSIS
        Destrava a fila de impressao: para o spooler, apaga trabalhos e inicia o spooler.
    .PARAMETER SpoolFolder
        Pasta da fila. Padrao: %SystemRoot%\System32\spool\PRINTERS.
    .EXAMPLE
        Reset-SDPrintQueue -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param([string]$SpoolFolder = (Join-Path $env:SystemRoot 'System32\spool\PRINTERS'))

    $Jobs = @()
    if (Test-Path -LiteralPath $SpoolFolder -PathType Container) {
        $Jobs = @(Get-ChildItem -LiteralPath $SpoolFolder -File -Force -ErrorAction SilentlyContinue)
    }
    $Action = 'Parar o spooler, apagar {0} arquivo(s) da fila e iniciar o spooler' -f $Jobs.Count
    if (-not $PSCmdlet.ShouldProcess('Spooler de impressao', $Action)) {
        return ConvertTo-SDRepairResult -Id 'FILA_IMPRESSAO' -Status 'SIMULADO' -Detail 'Simulação: o spooler não foi alterado.'
    }

    $Removed = 0
    $Stopped = $false
    try {
        & $script:Runner.StopService 'Spooler'
        $Stopped = $true
        if (Test-Path -LiteralPath $SpoolFolder -PathType Container) {
            $Jobs = @(Get-ChildItem -LiteralPath $SpoolFolder -File -Force -ErrorAction SilentlyContinue)
        }
        foreach ($Job in $Jobs) {
            try {
                & $script:Runner.RemoveFile $Job.FullName
                $Removed++
            }
            catch {
                Write-Verbose ('Arquivo da fila nao removido: {0}' -f $Job.Name)
            }
        }
    }
    finally {
        # O spooler sempre volta a rodar, mesmo se algo falhar no meio.
        try {
            & $script:Runner.StartService 'Spooler'
        }
        catch {
            if ($Stopped) {
                throw
            }
            Write-Verbose ('Nao foi possivel iniciar o Spooler apos falha ao parar: {0}' -f $_.Exception.Message)
        }
    }
    return ConvertTo-SDRepairResult -Id 'FILA_IMPRESSAO' -Status 'OK' -Target 'Spooler' `
        -Detail ('Spooler reiniciado; {0} arquivo(s) da fila apagado(s). Reenvie as impressões pendentes.' -f $Removed)
}

function Clear-SDDnsCache {
    <#
    .SYNOPSIS
        Limpa o cache DNS do Windows.
    .EXAMPLE
        Clear-SDDnsCache -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    if (-not $PSCmdlet.ShouldProcess('Cache DNS', 'Limpar')) {
        return ConvertTo-SDRepairResult -Id 'DNS_CACHE' -Status 'SIMULADO' -Detail 'Simulação: cache DNS não alterado.'
    }
    & $script:Runner.ClearDnsCache
    return ConvertTo-SDRepairResult -Id 'DNS_CACHE' -Status 'OK' -Detail 'Cache DNS limpo.'
}

function Update-SDIpLease {
    <#
    .SYNOPSIS
        Renova a concessao DHCP (ipconfig /renew).
    .EXAMPLE
        Update-SDIpLease -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param()

    if (-not $PSCmdlet.ShouldProcess('Adaptadores com DHCP', 'Renovar o endereco IP (ipconfig /renew)')) {
        return ConvertTo-SDRepairResult -Id 'RENOVAR_IP' -Status 'SIMULADO' -Detail 'Simulação: endereço IP não renovado.'
    }
    $Code = & $script:Runner.Native 'ipconfig.exe' @('/renew')
    if ($Code -eq 0) {
        return ConvertTo-SDRepairResult -Id 'RENOVAR_IP' -Status 'OK' -Detail 'Endereço IP renovado.'
    }
    return ConvertTo-SDRepairResult -Id 'RENOVAR_IP' -Status 'FALHA' -Detail ('ipconfig /renew terminou com código {0}. Verifique cabo, Wi-Fi e roteador.' -f $Code)
}

function Reset-SDNetworkStack {
    <#
    .SYNOPSIS
        Redefine Winsock e TCP/IP (netsh). Exige reiniciar o computador.
    .EXAMPLE
        Reset-SDNetworkStack -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param()

    if (-not $PSCmdlet.ShouldProcess('Pilha de rede (Winsock e TCP/IP)', 'Redefinir (netsh winsock reset; netsh int ip reset)')) {
        return ConvertTo-SDRepairResult -Id 'RESET_REDE' -Status 'SIMULADO' -Detail 'Simulação: configuração de rede não alterada.'
    }
    $Winsock = & $script:Runner.Native 'netsh.exe' @('winsock', 'reset')
    $Ip = & $script:Runner.Native 'netsh.exe' @('int', 'ip', 'reset')
    if ($Winsock -eq 0 -and $Ip -eq 0) {
        return ConvertTo-SDRepairResult -Id 'RESET_REDE' -Status 'OK' -Restart $true `
            -Detail 'Winsock e TCP/IP redefinidos. Reinicie o computador e reconfigure IP fixo ou proxy, se houver.'
    }
    return ConvertTo-SDRepairResult -Id 'RESET_REDE' -Status 'FALHA' -Restart $true `
        -Detail ('netsh terminou com códigos {0} (winsock) e {1} (ip). Reinicie e teste novamente.' -f $Winsock, $Ip)
}

function Start-SDStoppedService {
    <#
    .SYNOPSIS
        Inicia um servico automatico que esta parado.
    .PARAMETER Name
        Nome do servico (ex.: Spooler).
    .EXAMPLE
        Start-SDStoppedService -Name 'Spooler' -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9_.\-]{1,80}$')][string]$Name)

    $Service = Get-CimInstance -ClassName Win32_Service -Filter ("Name = '{0}'" -f $Name) -ErrorAction Stop
    if ($null -eq $Service) {
        return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'FALHA' -Target $Name -Detail 'Serviço não encontrado.'
    }
    if ([string]$Service.State -eq 'Running') {
        return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'NADA A FAZER' -Target $Name -Detail 'O serviço já está em execução.'
    }
    if ([string]$Service.StartMode -ne 'Auto') {
        return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'FALHA' -Target $Name `
            -Detail ('O serviço não é automático (início: {0}); o assistente não o altera.' -f $Service.StartMode)
    }
    if (-not $PSCmdlet.ShouldProcess($Name, 'Iniciar servico')) {
        return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'SIMULADO' -Target $Name -Detail 'Simulação: serviço não iniciado.'
    }
    try {
        & $script:Runner.StartService $Name
    }
    catch {
        return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'FALHA' -Target $Name `
            -Detail ('O serviço não iniciou: {0}' -f $_.Exception.Message)
    }
    return ConvertTo-SDRepairResult -Id 'INICIAR_SERVICO' -Status 'OK' -Target $Name -Detail 'Serviço iniciado.'
}

function Restart-SDProblemDevice {
    <#
    .SYNOPSIS
        Desativa e reativa um dispositivo com erro.
    .PARAMETER InstanceId
        Identificador do dispositivo (de Get-SDRepairableDevice).
    .EXAMPLE
        Restart-SDProblemDevice -InstanceId 'HDAUDIO\...' -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param([Parameter(Mandatory = $true)][ValidateLength(1, 400)][string]$InstanceId)

    $Escaped = $InstanceId.Replace('\', '\\').Replace("'", "\'")
    $Device = Get-CimInstance -ClassName Win32_PnPEntity -Filter ("PNPDeviceID = '{0}'" -f $Escaped) -ErrorAction Stop
    if ($null -eq $Device) {
        return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'FALHA' -Detail 'Dispositivo não encontrado.'
    }
    $Name = [string]$Device.Name
    if (-not (Test-SDDeviceRepairAllowed -Class ([string]$Device.PNPClass))) {
        return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'FALHA' -Target $Name `
            -Detail ('A classe {0} é protegida; o assistente não reinicia esse dispositivo.' -f $Device.PNPClass)
    }
    if ([int]$Device.ConfigManagerErrorCode -eq 0) {
        return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'NADA A FAZER' -Target $Name -Detail 'O dispositivo não está com erro.'
    }
    if (-not $PSCmdlet.ShouldProcess((ConvertTo-SDPlainText $Name), 'Desativar e reativar o dispositivo')) {
        return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'SIMULADO' -Target $Name -Detail 'Simulação: dispositivo não alterado.'
    }
    try {
        & $script:Runner.DisableDevice $InstanceId
    }
    finally {
        # Reativa sempre, mesmo se a desativacao falhar no meio.
        & $script:Runner.EnableDevice $InstanceId
    }

    $After = Get-CimInstance -ClassName Win32_PnPEntity -Filter ("PNPDeviceID = '{0}'" -f $Escaped) -ErrorAction SilentlyContinue
    if ($null -ne $After -and [int]$After.ConfigManagerErrorCode -eq 0) {
        return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'OK' -Target $Name -Detail 'Dispositivo reiniciado e funcionando.'
    }
    return ConvertTo-SDRepairResult -Id 'REINICIAR_DISPOSITIVO' -Status 'FALHA' -Target $Name `
        -Detail 'O dispositivo continua com erro: reinstale o driver pelo site do fabricante ou verifique o hardware.'
}

function Repair-SDWindowsSystem {
    <#
    .SYNOPSIS
        Repara a imagem e os arquivos do Windows: DISM /RestoreHealth e depois SFC /scannow.
    .EXAMPLE
        Repair-SDWindowsSystem -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
    param()

    if (-not $PSCmdlet.ShouldProcess('Windows', 'Executar DISM /RestoreHealth e SFC /scannow')) {
        return ConvertTo-SDRepairResult -Id 'REPARO_SISTEMA' -Status 'SIMULADO' -Detail 'Simulação: DISM e SFC não executados.'
    }
    $Dism = & $script:Runner.Native 'DISM.exe' @('/Online', '/Cleanup-Image', '/RestoreHealth')
    $Sfc = & $script:Runner.Native 'sfc.exe' @('/scannow')
    $Detail = 'DISM terminou com código {0} e SFC com código {1}. Detalhes do SFC em %SystemRoot%\Logs\CBS\CBS.log.' -f $Dism, $Sfc
    $Status = 'OK'
    if ($Dism -ne 0 -or $Sfc -ne 0) {
        $Status = 'FALHA'
    }
    return ConvertTo-SDRepairResult -Id 'REPARO_SISTEMA' -Status $Status -Detail $Detail -Restart ($Status -eq 'OK')
}

function Write-SDRepairLog {
    <#
    .SYNOPSIS
        Registra o resultado de um reparo em logs\reparos.csv.
    .DESCRIPTION
        Guarda data, reparo, alvo (nome do servico ou dispositivo), resultado e
        detalhe. Nao guarda IP, usuario nem nome do computador.
    .EXAMPLE
        Write-SDRepairLog -Result $Resultado -DataFolder $Pasta
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][psobject]$Result,
        [Parameter(Mandatory = $true)][string]$DataFolder
    )

    $LogFolder = Join-Path $DataFolder 'logs'
    if (-not (Test-Path -LiteralPath $LogFolder -PathType Container)) {
        New-Item -Path $LogFolder -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }
    $File = Join-Path $LogFolder 'reparos.csv'
    $Current = Get-Item -LiteralPath $File -ErrorAction SilentlyContinue
    if ($null -ne $Current -and $Current.Length -ge $script:MaxRepairLogBytes) {
        $Archive = Join-Path $LogFolder ('reparos-{0}.csv' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
        if (-not (Test-Path -LiteralPath $Archive)) {
            Move-Item -LiteralPath $File -Destination $Archive -ErrorAction Stop
        }
    }
    [pscustomobject][ordered]@{
        DataHora  = (Get-Date).ToString('o')
        Reparo    = $Result.Reparo
        Alvo      = $Result.Alvo
        Resultado = $Result.Resultado
        Detalhe   = $Result.Detalhe
    } | Export-Csv -LiteralPath $File -Append -NoTypeInformation -Encoding UTF8 -ErrorAction Stop
}

function Invoke-SDRepair {
    <#
    .SYNOPSIS
        Executa um reparo do catalogo, conferindo privilegios e registrando o resultado.
    .PARAMETER Id
        Identificador do reparo (Get-SDRepairCatalog).
    .PARAMETER Target
        Servico (INICIAR_SERVICO) ou InstanceId do dispositivo (REINICIAR_DISPOSITIVO).
    .PARAMETER DataFolder
        Pasta de dados; o log vai para logs\reparos.csv.
    .PARAMETER IncludeRecycleBin
        Para LIMPEZA_TEMP: esvazia tambem a Lixeira.
    .EXAMPLE
        Invoke-SDRepair -Id DNS_CACHE -DataFolder $Pasta -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('LIMPEZA_TEMP', 'FILA_IMPRESSAO', 'DNS_CACHE', 'RENOVAR_IP', 'RESET_REDE',
            'INICIAR_SERVICO', 'REINICIAR_DISPOSITIVO', 'REPARO_SISTEMA')]
        [string]$Id,

        [string]$Target,

        [Parameter(Mandatory = $true)][string]$DataFolder,

        [switch]$IncludeRecycleBin
    )

    $Definition = Get-SDRepairCatalog -Id $Id
    if ($Definition.RequerAdmin -and -not (Test-SDAdministrator)) {
        throw ('O reparo "{0}" exige administrador. Reabra o Souzas Desk como administrador.' -f (ConvertTo-SDPlainText $Definition.Nome))
    }
    if (($Id -eq 'INICIAR_SERVICO' -or $Id -eq 'REINICIAR_DISPOSITIVO') -and [string]::IsNullOrWhiteSpace($Target)) {
        throw ('O reparo {0} exige um alvo (-Target).' -f $Id)
    }

    $Result = switch ($Id) {
        'LIMPEZA_TEMP' { Clear-SDTempFile -IncludeRecycleBin:$IncludeRecycleBin }
        'FILA_IMPRESSAO' { Reset-SDPrintQueue }
        'DNS_CACHE' { Clear-SDDnsCache }
        'RENOVAR_IP' { Update-SDIpLease }
        # A confirmacao ja foi feita pelo menu ("SIM"); sem isso o ConfirmImpact High pediria de novo.
        'RESET_REDE' { Reset-SDNetworkStack -Confirm:$false }
        'INICIAR_SERVICO' { Start-SDStoppedService -Name $Target }
        'REINICIAR_DISPOSITIVO' { Restart-SDProblemDevice -InstanceId $Target }
        'REPARO_SISTEMA' { Repair-SDWindowsSystem }
    }

    if ($Result.Resultado -ne 'SIMULADO') {
        try {
            Write-SDRepairLog -Result $Result -DataFolder $DataFolder
        }
        catch {
            Write-Warning 'Nao foi possivel gravar o registro do reparo.'
        }
    }
    return $Result
}

Export-ModuleMember -Function Test-SDAdministrator, Get-SDRepairCatalog, Get-SDRepairSuggestion, `
    Get-SDRepairableService, Get-SDRepairableDevice, Test-SDDeviceRepairAllowed, Get-SDStaticIpInterface, `
    Checkpoint-SDRestorePoint, Clear-SDTempFile, Reset-SDPrintQueue, Clear-SDDnsCache, Update-SDIpLease, `
    Reset-SDNetworkStack, Start-SDStoppedService, Restart-SDProblemDevice, Repair-SDWindowsSystem, `
    Write-SDRepairLog, Invoke-SDRepair
