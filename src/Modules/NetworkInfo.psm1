# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.
<#
.SYNOPSIS
    Consulta dados das interfaces de rede e testa ping opcional.
#>
# Fonte principal. Substituida nos testes para simular a falha conhecida do
# Get-NetIPConfiguration ("Cannot convert System.Object[] ... CimInstance"),
# que ocorre com adaptadores duplicados ou virtuais (VPN, Hyper-V).
$script:IPConfigurationProvider = { Get-NetIPConfiguration -ErrorAction Stop }

function Get-SDNetworkInfoFallback {
    <#
    .SYNOPSIS
        Monta a configuracao de rede sem Get-NetIPConfiguration.
    .DESCRIPTION
        Usa Get-NetAdapter, Get-NetIPAddress, Get-NetRoute e
        Get-DnsClientServerAddress, consultados por interface. Retorna o mesmo
        formato de Get-SDNetworkInfo. Usada quando a fonte principal falha.
    .EXAMPLE
        Get-SDNetworkInfoFallback
    #>
    [CmdletBinding()]
    param()

    $Adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' } | Sort-Object -Property ifIndex)
    foreach ($Adapter in $Adapters) {
        $Index = [int]$Adapter.ifIndex
        $Addresses = @(Get-NetIPAddress -InterfaceIndex $Index -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                ForEach-Object { [string]$_.IPAddress })
        if ($Addresses.Count -eq 0) {
            continue
        }
        $Gateways = @(Get-NetRoute -InterfaceIndex $Index -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
                ForEach-Object { [string]$_.NextHop })
        $Dns = @(Get-DnsClientServerAddress -InterfaceIndex $Index -ErrorAction SilentlyContinue |
                ForEach-Object { $_.ServerAddresses } | Where-Object { $_ })

        [pscustomobject][ordered]@{
            Interface = [string]$Adapter.Name
            IPv4      = $Addresses -join ', '
            Gateway   = $Gateways -join ', '
            DNS       = $Dns -join ', '
        }
    }
}

function Get-SDNetworkInfo {
    <#
    .SYNOPSIS
        Lista as interfaces ativas com IPv4, gateway e DNS.
    .DESCRIPTION
        Usa Get-NetIPConfiguration; se ele falhar (erro conhecido em alguns
        ambientes), usa Get-SDNetworkInfoFallback, que retorna o mesmo formato.
    .EXAMPLE
        Get-SDNetworkInfo | Format-Table
    #>
    [CmdletBinding()]
    param()

    try {
        $Configurations = @(& $script:IPConfigurationProvider |
                Where-Object { $null -ne $_.IPv4Address -and $null -ne $_.NetAdapter -and $_.NetAdapter.Status -eq 'Up' })
    }
    catch {
        Write-Verbose ('Get-NetIPConfiguration falhou ({0}); usando consulta alternativa.' -f $_.Exception.Message)
        Get-SDNetworkInfoFallback
        return
    }

    foreach ($Config in $Configurations) {
        $IPv4 = @($Config.IPv4Address | ForEach-Object { $_.IPAddress }) -join ', '
        $Gateway = @($Config.IPv4DefaultGateway | ForEach-Object { $_.NextHop }) -join ', '
        $DNS = @($Config.DNSServer.ServerAddresses | Where-Object { $_ }) -join ', '

        [pscustomobject][ordered]@{
            Interface = $Config.InterfaceAlias
            IPv4      = $IPv4
            Gateway   = $Gateway
            DNS       = $DNS
        }
    }
}

function Test-SDValidTarget {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Target
    )

    if ([string]::IsNullOrWhiteSpace($Target) -or $Target.Length -gt 253) {
        return $false
    }

    $Address = $null

    if ($Target.Contains(':')) {
        if ($Target -notmatch '^[0-9A-Fa-f:.]+$') {
            return $false
        }

        if (-not [System.Net.IPAddress]::TryParse($Target, [ref]$Address)) {
            return $false
        }

        return ($Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetworkV6)
    }

    if ($Target -match '^[0-9.]+$') {
        if ($Target -notmatch '^([0-9]{1,3}\.){3}[0-9]{1,3}$') {
            return $false
        }

        if (-not [System.Net.IPAddress]::TryParse($Target, [ref]$Address)) {
            return $false
        }

        return ($Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork)
    }

    if ($Target -notmatch '^[A-Za-z0-9.-]+$') {
        return $false
    }

    foreach ($Label in $Target.Split('.')) {
        if ($Label.Length -gt 63 -or
            $Label -notmatch '^[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?$') {
            return $false
        }
    }

    return $true
}

function Test-SDConnectivity {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Target
    )

    if (-not (Test-SDValidTarget -Target $Target)) {
        throw 'Destino invalido. Informe um IPv4, IPv6 ou hostname valido.'
    }

    $Responded = [bool](
        Test-Connection -ComputerName $Target -Count 2 -Quiet -ErrorAction SilentlyContinue
    )

    [pscustomobject][ordered]@{
        Destino          = $Target
        RespondeuAoPing = $Responded
        Observacao      = if ($Responded) {
            'O destino respondeu.'
        }
        else {
            'Sem resposta ICMP; isso nao prova falta de rede.'
        }
    }
}

function Test-SDDnsResolution {
    <#
    .SYNOPSIS
        Testa se um nome e resolvido pelo DNS configurado e mede o tempo.
    .PARAMETER Name
        Nome a resolver (hostname, nao IP).
    .EXAMPLE
        Test-SDDnsResolution -Name 'www.microsoft.com'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name
    )

    $Address = $null
    if (-not (Test-SDValidTarget -Target $Name) -or
        [System.Net.IPAddress]::TryParse($Name, [ref]$Address)) {
        throw 'Nome invalido. Informe um hostname, por exemplo www.microsoft.com.'
    }

    $Timer = [System.Diagnostics.Stopwatch]::StartNew()
    $Records = @()
    $Detail = ''
    try {
        $Records = @(Resolve-DnsName -Name $Name -DnsOnly -ErrorAction Stop |
                Where-Object { $_.Type -eq 'A' -or $_.Type -eq 'AAAA' })
    }
    catch {
        $Detail = $_.Exception.Message
    }
    $Timer.Stop()

    $Resolved = ($Records.Count -gt 0)
    if ($Resolved) {
        $Detail = ('{0} endereco(s) encontrado(s).' -f $Records.Count)
    }
    elseif ([string]::IsNullOrWhiteSpace($Detail)) {
        $Detail = 'Nenhum endereco A/AAAA retornado.'
    }

    [pscustomobject][ordered]@{
        Nome       = $Name
        Resolvido  = $Resolved
        TempoMs    = [int]$Timer.ElapsedMilliseconds
        Enderecos  = (@($Records | ForEach-Object { $_.IPAddress }) -join ', ')
        Observacao = $Detail
    }
}

function Test-SDTcpPort {
    <#
    .SYNOPSIS
        Testa se uma porta TCP aceita conexao, com tempo limite curto.
    .DESCRIPTION
        Mais rapido que Test-NetConnection e util quando ICMP e bloqueado.
    .EXAMPLE
        Test-SDTcpPort -Target 'www.microsoft.com' -Port 443
    #>
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Target,

        [ValidateRange(1, 65535)]
        [int]$Port = 443,

        [ValidateRange(100, 30000)]
        [int]$TimeoutMs = 3000
    )

    if (-not (Test-SDValidTarget -Target $Target)) {
        throw 'Destino invalido. Informe um IPv4, IPv6 ou hostname valido.'
    }

    $Client = New-Object System.Net.Sockets.TcpClient
    try {
        $Task = $Client.ConnectAsync($Target, $Port)
        if (-not $Task.Wait($TimeoutMs)) {
            return $false
        }
        return $Client.Connected
    }
    catch {
        return $false
    }
    finally {
        $Client.Close()
    }
}

function Resolve-SDConnectivityVerdict {
    <#
    .SYNOPSIS
        Interpreta as etapas do diagnostico de conectividade (logica pura).
    .DESCRIPTION
        O texto tem acentos (vai para o HTML); no console use ConvertTo-SDPlainText.
    .PARAMETER Step
        Objetos com as propriedades Etapa e Resultado (OK, FALHA, IGNORADO).
    .EXAMPLE
        Resolve-SDConnectivityVerdict -Step $Etapas
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [psobject[]]$Step
    )

    $Result = @{}
    foreach ($Item in $Step) {
        $Result[[string]$Item.Etapa] = [string]$Item.Resultado
    }

    if ($Result['Adaptador'] -ne 'OK') {
        return 'Sem adaptador ativo com IPv4: verifique cabo, Wi-Fi ou driver de rede.'
    }
    if ($Result['Gateway'] -eq 'FALHA' -and $Result['Internet'] -ne 'OK' -and $Result['HTTPS'] -ne 'OK') {
        return 'O roteador (gateway) não respondeu: problema provável na rede local ou no roteador.'
    }
    if ($Result['DNS'] -eq 'FALHA' -and ($Result['Internet'] -eq 'OK')) {
        return 'Há internet, mas o DNS falhou: verifique os servidores DNS configurados.'
    }
    if ($Result['DNS'] -eq 'FALHA') {
        return 'O DNS falhou e a internet não respondeu: problema provável no provedor ou no roteador.'
    }
    if ($Result['HTTPS'] -eq 'OK') {
        return 'Conectividade OK: rede local, DNS e acesso HTTPS funcionando.'
    }
    if ($Result['Internet'] -eq 'OK') {
        return 'Há internet (ICMP), mas o HTTPS falhou: verifique firewall, proxy ou antivírus.'
    }
    return 'Rede local OK, mas sem acesso externo: verifique provedor, proxy ou firewall.'
}

function Invoke-SDConnectivityCheck {
    <#
    .SYNOPSIS
        Diagnostico de conectividade em etapas: adaptador, gateway, DNS, internet e HTTPS.
    .DESCRIPTION
        Somente leitura. Envia pings ICMP ao gateway e ao destino externo,
        consulta o DNS e abre uma conexao TCP na porta 443.
        A saida nao mostra o IP do gateway.
    .PARAMETER ExternalTarget
        IP externo usado no teste ICMP.
    .PARAMETER DnsName
        Nome usado nos testes de DNS e HTTPS.
    .EXAMPLE
        Invoke-SDConnectivityCheck
    #>
    [CmdletBinding()]
    param(
        [string]$ExternalTarget = '1.1.1.1',
        [string]$DnsName = 'www.microsoft.com'
    )

    $Steps = New-Object System.Collections.ArrayList

    function Add-Step([string]$Name, [string]$Status, [string]$Detail) {
        [void]$Steps.Add([pscustomobject][ordered]@{
                Etapa     = $Name
                Resultado = $Status
                Detalhe   = $Detail
            })
    }

    # 1. Adaptador
    $Connections = @(Get-SDNetworkInfo)
    if ($Connections.Count -eq 0) {
        Add-Step 'Adaptador' 'FALHA' 'Nenhuma interface ativa com IPv4.'
    }
    else {
        Add-Step 'Adaptador' 'OK' ('{0} interface(s) ativa(s).' -f $Connections.Count)
    }

    # 2. Gateway
    $Gateways = @($Connections | ForEach-Object { ($_.Gateway -split ',\s*') } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($Gateways.Count -eq 0) {
        Add-Step 'Gateway' 'IGNORADO' 'Nenhum gateway padrao configurado.'
    }
    elseif ([bool](Test-Connection -ComputerName $Gateways[0] -Count 2 -Quiet -ErrorAction SilentlyContinue)) {
        Add-Step 'Gateway' 'OK' 'O gateway respondeu ao ping.'
    }
    else {
        Add-Step 'Gateway' 'FALHA' 'Sem resposta ICMP do gateway (alguns roteadores bloqueiam ping).'
    }

    # 3. DNS
    $Dns = Test-SDDnsResolution -Name $DnsName
    if ($Dns.Resolvido) {
        Add-Step 'DNS' 'OK' ('{0} resolvido em {1} ms.' -f $DnsName, $Dns.TempoMs)
    }
    else {
        Add-Step 'DNS' 'FALHA' ('Nao foi possivel resolver {0}.' -f $DnsName)
    }

    # 4. Internet (ICMP)
    if (-not (Test-SDValidTarget -Target $ExternalTarget)) {
        throw 'Destino externo invalido.'
    }
    if ([bool](Test-Connection -ComputerName $ExternalTarget -Count 2 -Quiet -ErrorAction SilentlyContinue)) {
        Add-Step 'Internet' 'OK' ('{0} respondeu ao ping.' -f $ExternalTarget)
    }
    else {
        Add-Step 'Internet' 'FALHA' ('{0} nao respondeu ao ping.' -f $ExternalTarget)
    }

    # 5. HTTPS (TCP 443)
    if (-not $Dns.Resolvido) {
        Add-Step 'HTTPS' 'IGNORADO' 'Depende da resolucao DNS.'
    }
    elseif (Test-SDTcpPort -Target $DnsName -Port 443) {
        Add-Step 'HTTPS' 'OK' ('Conexao TCP 443 com {0} aberta.' -f $DnsName)
    }
    else {
        Add-Step 'HTTPS' 'FALHA' ('Sem conexao TCP 443 com {0}.' -f $DnsName)
    }

    [pscustomobject][ordered]@{
        Etapas    = @($Steps)
        Conclusao = Resolve-SDConnectivityVerdict -Step @($Steps)
    }
}

Export-ModuleMember -Function Get-SDNetworkInfo, Get-SDNetworkInfoFallback, Test-SDConnectivity, Test-SDValidTarget, `
    Test-SDDnsResolution, Test-SDTcpPort, Resolve-SDConnectivityVerdict, Invoke-SDConnectivityCheck
