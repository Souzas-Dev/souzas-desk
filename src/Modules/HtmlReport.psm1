#Requires -Version 5.1
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Eduardo Souza (Souzas Dev) - By Souzas Dev
# Licenca GPLv3 com termos adicionais (Secao 7). Veja LICENSE e NOTICE.

<#
.SYNOPSIS
    Relatorios HTML para o cliente: por maquina e consolidado da empresa.

.DESCRIPTION
    Os arquivos sao autocontidos (CSS embutido, sem scripts nem recursos
    externos, com Content-Security-Policy). Todo texto passa por HtmlEncode.
    Os nomes de propriedade dos objetos continuam tecnicos (estaveis para JSON);
    os rotulos em portugues sao aplicados somente aqui, na apresentacao.
    O HTML pode ter acentos: a restricao de acentos vale so para o console.
#>

Import-Module -Name (Join-Path $PSScriptRoot 'AppInfo.psm1') -ErrorAction Stop

$script:PtBr = [System.Globalization.CultureInfo]::GetCultureInfo('pt-BR')

$script:ColumnLabels = @{
    Sistema        = 'Sistema'
    Versao         = 'Versão'
    Build          = 'Build'
    Arquitetura    = 'Arquitetura'
    Processador    = 'Processador'
    MemoriaGB      = 'Memória (GB)'
    HorasLigado    = 'Ligado há (horas)'
    Etapa          = 'Etapa'
    Resultado      = 'Resultado'
    Unidade        = 'Unidade'
    SistemaArquivo = 'Sistema de arquivos'
    TotalGB        = 'Total (GB)'
    LivreGB        = 'Livre (GB)'
    PercentLivre   = '% livre'
    Situacao       = 'Situação'
    Disco          = 'Disco'
    Tipo           = 'Tipo'
    TamanhoGB      = 'Tamanho (GB)'
    Saude          = 'Saúde'
    Servico        = 'Serviço'
    Descricao      = 'Descrição'
    Estado         = 'Estado'
    Inicio         = 'Início'
    Total          = 'Total'
    Offline        = 'Offline'
    ComFilaParada  = 'Com fila parada'
    TemPadrao      = 'Tem impressora padrão'
    Dispositivo    = 'Dispositivo'
    Classe         = 'Classe'
    Codigo         = 'Código'
    Problema       = 'Problema'
    SemAssinatura  = 'Sem assinatura'
    Log            = 'Log'
    Nivel          = 'Nível'
    Origem         = 'Origem'
    Id             = 'Id'
    Ocorrencias    = 'Ocorrências'
    UltimaVez      = 'Última vez'
    Secao          = 'Seção'
    Erro           = 'Erro'
    Area           = 'Área'
    Mensagem       = 'Ponto de atenção'
    Recomendacao   = 'Recomendação'
    Maquina        = 'Máquina'
    Windows        = 'Windows'
    MenorLivre     = 'Menor % livre'
    Conectividade  = 'Conectividade'
    Pontos         = 'Pontos de atenção'
    Maquinas       = 'Máquinas'
}

# Valores tecnicos (Windows em ingles e codigos internos) -> texto do relatorio.
$script:ValueLabels = @{
    'Running'        = 'Em execução'
    'Stopped'        = 'Parado'
    'Paused'         = 'Pausado'
    'Start Pending'  = 'Iniciando'
    'Stop Pending'   = 'Parando'
    'Auto'           = 'Automático'
    'Manual'         = 'Manual'
    'Disabled'       = 'Desativado'
    'Boot'           = 'Inicialização'
    'Healthy'        = 'Saudável'
    'Warning'        = 'Atenção'
    'Unhealthy'      = 'Com defeito'
    'Unknown'        = 'Desconhecido'
    'POUCO ESPACO'   = 'Pouco espaço'
    'ATENCAO'        = 'Atenção'
    'DESATIVADO'     = 'Desativado'
    'FILA PARADA?'   = 'Fila parada?'
    'AUSENTE'        = 'Ausente'
    'OFFLINE'        = 'Offline'
    'FALHA'          = 'Falha'
    'IGNORADO'       = 'Ignorado'
    'Nao encontrado' = 'Não encontrado'
    'Critico'        = 'Crítico'
    'System'         = 'Sistema'
    'Application'    = 'Aplicativo'
}

# Colunas cuja cor depende do valor.
$script:StatusColumns = @('Situacao', 'Resultado', 'Saude', 'Conectividade')

function ConvertTo-SDHtmlText {
    # Funcao interna (nao exportada): escapa texto para HTML.
    # No .NET Framework, WebUtility.HtmlEncode tambem converte letras acentuadas
    # em entidades numericas (o -> &#243;). Aqui so os caracteres com significado
    # em HTML sao escapados; o arquivo e UTF-8 e os acentos ficam legiveis.
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }
    $Text = [string]$Value
    $Text = $Text.Replace('&', '&amp;')
    $Text = $Text.Replace('<', '&lt;').Replace('>', '&gt;')
    return $Text.Replace('"', '&quot;').Replace("'", '&#39;')
}

function ConvertTo-SDDisplayValue {
    # Funcao interna (nao exportada): traduz e formata um valor para exibicao.
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }
    if ($Value -is [bool]) {
        if ($Value) { return 'Sim' }
        return 'Não'
    }
    if ($Value -is [double] -or $Value -is [decimal] -or $Value -is [single]) {
        return $Value.ToString('0.##', $script:PtBr)
    }
    $Text = [string]$Value
    if ($script:ValueLabels.ContainsKey($Text)) {
        return $script:ValueLabels[$Text]
    }
    return $Text
}

function Get-SDStatusClass {
    # Funcao interna (nao exportada): classe CSS pela situacao (valor original).
    param([AllowNull()][object]$Value)

    switch -Regex ([string]$Value) {
        '^(OK|Healthy)$' { return 'ok' }
        '^(IGNORADO|DESATIVADO|Disabled)$' { return 'info' }
        '^$' { return '' }
        default { return 'alerta' }
    }
}

function ConvertTo-SDHtmlTable {
    # Funcao interna (nao exportada): tabela HTML traduzida e escapada.
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Rows,
        [string]$EmptyText = 'Nenhum item encontrado.',
        [string[]]$Property
    )

    $Items = @($Rows | Where-Object { $null -ne $_ })
    if ($Items.Count -eq 0) {
        return ('<p class="vazio">{0}</p>' -f (ConvertTo-SDHtmlText $EmptyText))
    }

    $Columns = $Property
    if ($null -eq $Columns -or $Columns.Count -eq 0) {
        $Columns = @($Items[0].PSObject.Properties | ForEach-Object { $_.Name })
    }

    $Builder = New-Object System.Text.StringBuilder
    [void]$Builder.Append('<table><thead><tr>')
    foreach ($Column in $Columns) {
        $Header = $Column
        if ($script:ColumnLabels.ContainsKey($Column)) {
            $Header = $script:ColumnLabels[$Column]
        }
        [void]$Builder.AppendFormat('<th>{0}</th>', (ConvertTo-SDHtmlText $Header))
    }
    [void]$Builder.Append('</tr></thead><tbody>')
    foreach ($Item in $Items) {
        [void]$Builder.Append('<tr>')
        foreach ($Column in $Columns) {
            $Raw = $Item.$Column
            $Class = ''
            if ($script:StatusColumns -contains $Column) {
                $Css = Get-SDStatusClass $Raw
                if ($Css) {
                    $Class = ' class="{0}"' -f $Css
                }
            }
            [void]$Builder.AppendFormat('<td{0}>{1}</td>', $Class, (ConvertTo-SDHtmlText (ConvertTo-SDDisplayValue $Raw)))
        }
        [void]$Builder.Append('</tr>')
    }
    [void]$Builder.Append('</tbody></table>')
    return $Builder.ToString()
}

function ConvertTo-SDHtmlPage {
    # Funcao interna (nao exportada): pagina completa com cabecalho, CSS e avisos legais.
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [string[]]$HeaderLine = @(),
        [Parameter(Mandatory = $true)][string]$Body
    )

    $Lines = (@($HeaderLine | Where-Object { $_ }) | ForEach-Object {
            '<p>{0}</p>' -f (ConvertTo-SDHtmlText $_)
        }) -join "`n"
    $Notice = (@(Get-SDLegalNotice) | ForEach-Object { ConvertTo-SDHtmlText $_ }) -join '<br>'
    $SafeTitle = ConvertTo-SDHtmlText $Title

    return @"
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>$SafeTitle - Souzas Desk</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;color:#1f2933;margin:0;background:#f5f7fa}
header{background:#0b3d5c;color:#fff;padding:24px 32px}
header h1{margin:0 0 4px;font-size:24px}
header p{margin:2px 0;opacity:.9}
main{max-width:1000px;margin:0 auto;padding:16px 32px 32px}
h2{font-size:18px;margin:28px 0 8px;color:#0b3d5c;border-bottom:1px solid #d9e2ec;padding-bottom:4px}
h3{font-size:15px;margin:16px 0 6px}
table{border-collapse:collapse;width:100%;background:#fff;font-size:13px}
th,td{border:1px solid #d9e2ec;padding:6px 8px;text-align:left;vertical-align:top}
th{background:#e4ecf3}
td.ok{color:#1b7a3a;font-weight:600}
td.alerta{color:#b42318;font-weight:600}
td.info{color:#52606d}
.resumo{border-radius:6px;padding:12px 20px;margin-top:20px}
.resumo h2{border:0;margin:4px 0 8px}
.resumo.ok{background:#e3f7e8}
.resumo.alerta{background:#fdecea}
.resumo table{background:#fff}
.tecnico{margin-top:40px;border-top:3px solid #d9e2ec}
.vazio,.nota{color:#52606d;font-size:13px}
footer{max-width:1000px;margin:0 auto;padding:16px 32px 40px;color:#52606d;font-size:12px}
@media print{body{background:#fff}header{background:#fff;color:#000;border-bottom:2px solid #000}.tecnico{page-break-before:always}}
</style>
</head>
<body>
<header>
<h1>$SafeTitle</h1>
$Lines
</header>
<main>
$Body
</main>
<footer>$Notice</footer>
</body>
</html>
"@
}

function Get-SDAlertList {
    # Funcao interna (nao exportada): alertas do resumo, aceitando o formato antigo (texto).
    param([psobject]$Summary)

    foreach ($Alert in @($Summary.Alertas | Where-Object { $null -ne $_ })) {
        if ($Alert -is [string]) {
            [pscustomobject][ordered]@{ Area = '-'; Mensagem = $Alert; Recomendacao = '-' }
        }
        else {
            $Alert
        }
    }
}

function ConvertTo-SDMachineHtml {
    # Funcao interna (nao exportada): corpo HTML do diagnostico de uma maquina.
    param([Parameter(Mandatory = $true)][psobject]$Summary)

    $Body = New-Object System.Text.StringBuilder
    $Alerts = @(Get-SDAlertList -Summary $Summary)

    if ($Alerts.Count -eq 0) {
        [void]$Body.Append('<section class="resumo ok"><h2>Resumo</h2><p>Nenhum ponto de atenção encontrado nos diagnósticos executados.</p></section>')
    }
    else {
        [void]$Body.AppendFormat('<section class="resumo alerta"><h2>Resumo: {0} ponto(s) de atenção</h2>', $Alerts.Count)
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows $Alerts -Property @('Area', 'Mensagem', 'Recomendacao')))
        [void]$Body.Append('</section>')
    }

    [void]$Body.Append('<h2>Sistema</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Sistema) -EmptyText 'Não consultado.'))

    if ($null -ne $Summary.Conectividade) {
        [void]$Body.Append('<h2>Conectividade</h2>')
        [void]$Body.AppendFormat('<p>{0}</p>', (ConvertTo-SDHtmlText ([string]$Summary.Conectividade.Conclusao)))
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Conectividade.Etapas)))
    }

    [void]$Body.Append('<h2>Armazenamento</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Volumes)))
    if (@($Summary.Discos | Where-Object { $null -ne $_ }).Count -gt 0) {
        [void]$Body.Append('<h3>Saúde dos discos</h3>')
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Discos)))
    }

    [void]$Body.Append('<h2>Impressoras</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Impressoras) -EmptyText 'Não consultado.'))

    [void]$Body.Append('<h2>Dispositivos com problema</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.DispositivosComProblema) -EmptyText 'Nenhum dispositivo com problema.'))

    # Detalhes tecnicos: uteis ao tecnico, mas assustam quem nao e da area.
    [void]$Body.Append('<section class="tecnico"><h2>Detalhes técnicos</h2>')
    [void]$Body.Append('<p class="nota">Informações para o técnico. Erros isolados são comuns no Windows; merecem atenção os eventos críticos e os que se repetem muito.</p>')

    [void]$Body.Append('<h3>Serviços principais</h3>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Servicos)))
    if ($null -ne $Summary.ServicosAutoParados) {
        [void]$Body.AppendFormat('<p class="nota">Serviços automáticos parados no total: {0}. Alguns iniciam sob demanda e param sozinhos; o número é um indício, não um defeito confirmado.</p>',
            (ConvertTo-SDHtmlText $Summary.ServicosAutoParados))
    }

    [void]$Body.Append('<h3>Drivers</h3>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Drivers) -EmptyText 'Não consultado.'))

    [void]$Body.AppendFormat('<h3>Eventos críticos e de erro (últimos {0} dias)</h3>', (ConvertTo-SDHtmlText $Summary.DiasEventos))
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Eventos) -EmptyText 'Nenhum evento crítico ou de erro no período.'))

    if (@($Summary.Erros | Where-Object { $null -ne $_ }).Count -gt 0) {
        [void]$Body.Append('<h3>Seções não consultadas</h3>')
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Summary.Erros)))
    }
    [void]$Body.Append('</section>')

    [void]$Body.Append('<p class="nota">Diagnóstico somente de leitura: nenhuma configuração do Windows foi alterada. Este relatório omite IP, nome do computador, usuário, nomes de impressora e mensagens de eventos.</p>')
    return $Body.ToString()
}

function Get-SDTimestamp {
    # Funcao interna (nao exportada): carimbo usado nos nomes de arquivo.
    param([datetime]$Date)
    return $Date.ToString('yyyyMMdd-HHmmss-fff')
}

function Initialize-SDReportFolder {
    # Funcao interna (nao exportada): cria e resolve a pasta reports.
    param([Parameter(Mandatory = $true)][string]$DataFolder)

    $Folder = Join-Path $DataFolder 'reports'
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) {
        New-Item -Path $Folder -ItemType Directory -Force -ErrorAction Stop | Out-Null
    }
    # Caminho absoluto: metodos .NET usam a pasta do processo, nao a do PowerShell.
    return (Resolve-Path -LiteralPath $Folder -ErrorAction Stop).ProviderPath
}

function Export-SDHtmlReport {
    <#
    .SYNOPSIS
        Gera o relatorio HTML de uma maquina e guarda o resumo em JSON.
    .DESCRIPTION
        Grava reports\relatorio-<data>.html e reports\diagnostico-<data>.json.
        O JSON e o mesmo resumo do HTML e alimenta Export-SDCompanyReport.
        Nenhum dos dois contem IP, nome do computador, usuario, nomes de
        impressora nem mensagens de eventos.
    .PARAMETER Summary
        Objeto retornado por Get-SDDiagnosticSummary.
    .PARAMETER DataFolder
        Pasta de dados; os arquivos vao para a subpasta reports.
    .PARAMETER Technician
        Nome opcional do tecnico ou empresa responsavel.
    .OUTPUTS
        System.String (caminho do HTML)
    .EXAMPLE
        Export-SDHtmlReport -Summary (Get-SDDiagnosticSummary -Label 'Recepcao') -DataFolder $env:TEMP
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true)][psobject] $Summary,
        [Parameter(Mandatory = $true)][string] $DataFolder,
        [ValidateLength(0, 80)][string] $Technician
    )

    if ($null -eq $Summary.PSObject.Properties['Alertas'] -or $null -eq $Summary.PSObject.Properties['Erros']) {
        throw 'Resumo de diagnostico invalido: use Get-SDDiagnosticSummary.'
    }

    $Folder = Initialize-SDReportFolder -DataFolder $DataFolder
    $Generated = Get-Date
    $Stamp = Get-SDTimestamp $Generated

    $Header = New-Object System.Collections.ArrayList
    $Company = [string]$Summary.Empresa
    $Label = [string]$Summary.Rotulo
    if (-not [string]::IsNullOrWhiteSpace($Company)) { [void]$Header.Add(('Empresa: {0}' -f $Company.Trim())) }
    if (-not [string]::IsNullOrWhiteSpace($Label)) { [void]$Header.Add(('Máquina: {0}' -f $Label.Trim())) }
    [void]$Header.Add(('Souzas Desk v{0} | Gerado em {1}' -f $Summary.Versao, $Generated.ToString('dd/MM/yyyy HH:mm')))
    if (-not [string]::IsNullOrWhiteSpace($Technician)) { [void]$Header.Add(('Responsável: {0}' -f $Technician.Trim())) }

    $Html = ConvertTo-SDHtmlPage -Title 'Relatório de diagnóstico' -HeaderLine @($Header) -Body (ConvertTo-SDMachineHtml -Summary $Summary)

    $Encoding = New-Object System.Text.UTF8Encoding($false)
    $HtmlPath = Join-Path $Folder ('relatorio-{0}.html' -f $Stamp)
    $JsonPath = Join-Path $Folder ('diagnostico-{0}.json' -f $Stamp)
    [System.IO.File]::WriteAllText($HtmlPath, $Html, $Encoding)
    [System.IO.File]::WriteAllText($JsonPath, ($Summary | ConvertTo-Json -Depth 6), $Encoding)

    return $HtmlPath
}

function Get-SDSavedDiagnostic {
    <#
    .SYNOPSIS
        Le os diagnosticos salvos (diagnostico-*.json) de uma pasta de dados.
    .PARAMETER DataFolder
        Pasta de dados do Souzas Desk.
    .PARAMETER Company
        Filtra pela empresa (sem diferenciar maiusculas).
    .EXAMPLE
        Get-SDSavedDiagnostic -DataFolder 'E:\dados' -Company 'Empresa X'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$DataFolder,
        [string]$Company
    )

    $Folder = Join-Path $DataFolder 'reports'
    if (-not (Test-Path -LiteralPath $Folder -PathType Container)) {
        return
    }

    $Files = @(Get-ChildItem -LiteralPath $Folder -File -Filter 'diagnostico-*.json' | Sort-Object -Property Name)
    foreach ($File in $Files) {
        try {
            $Data = [System.IO.File]::ReadAllText($File.FullName) | ConvertFrom-Json -ErrorAction Stop
        }
        catch {
            Write-Warning ('Diagnostico ignorado (arquivo invalido): {0}' -f $File.Name)
            continue
        }
        if (-not [string]::IsNullOrWhiteSpace($Company) -and
            -not [string]::Equals(([string]$Data.Empresa).Trim(), $Company.Trim(), [StringComparison]::OrdinalIgnoreCase)) {
            continue
        }
        $Data | Add-Member -NotePropertyName 'Arquivo' -NotePropertyValue $File.Name -Force
        $Data
    }
}

function Export-SDCompanyReport {
    <#
    .SYNOPSIS
        Gera um relatorio HTML unico da empresa a partir dos diagnosticos de varias maquinas.
    .DESCRIPTION
        Usa os diagnostico-*.json da pasta reports com o mesmo nome de empresa.
        Se a mesma maquina (rotulo) foi diagnosticada mais de uma vez, vale o
        diagnostico mais recente. Agrupa as recomendacoes para facilitar o orcamento.
    .PARAMETER DataFolder
        Pasta de dados onde estao os diagnosticos.
    .PARAMETER Company
        Nome da empresa, igual ao informado no diagnostico de cada maquina.
    .PARAMETER Technician
        Nome opcional do tecnico ou empresa responsavel.
    .OUTPUTS
        System.String (caminho do HTML)
    .EXAMPLE
        Export-SDCompanyReport -DataFolder 'E:\dados' -Company 'Empresa X' -Technician 'Souzas Dev'
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory = $true)][string]$DataFolder,
        [Parameter(Mandatory = $true)][ValidateLength(1, 80)][string]$Company,
        [ValidateLength(0, 80)][string]$Technician
    )

    $All = @(Get-SDSavedDiagnostic -DataFolder $DataFolder -Company $Company)
    if ($All.Count -eq 0) {
        throw ('Nenhum diagnostico encontrado para a empresa "{0}". Execute a opcao 12 em cada maquina informando essa empresa.' -f (ConvertTo-SDPlainText $Company))
    }

    # Mais recente por maquina (o nome do arquivo tem data e hora ordenaveis).
    $Machines = New-Object System.Collections.ArrayList
    $Unnamed = 0
    foreach ($Group in ($All | Group-Object -Property { ([string]$_.Rotulo).Trim().ToUpperInvariant() })) {
        $Latest = $Group.Group | Sort-Object -Property Arquivo | Select-Object -Last 1
        if ([string]::IsNullOrWhiteSpace($Group.Name)) {
            # Sem rotulo: cada diagnostico conta como uma maquina diferente.
            foreach ($Item in $Group.Group) {
                $Unnamed++
                $Item | Add-Member -NotePropertyName 'Maquina' -NotePropertyValue ('Sem identificação {0}' -f $Unnamed) -Force
                [void]$Machines.Add($Item)
            }
        }
        else {
            $Latest | Add-Member -NotePropertyName 'Maquina' -NotePropertyValue ([string]$Latest.Rotulo).Trim() -Force
            [void]$Machines.Add($Latest)
        }
    }
    $Machines = @($Machines | Sort-Object -Property Maquina)

    $Overview = foreach ($Machine in $Machines) {
        $Alerts = @(Get-SDAlertList -Summary $Machine)
        $MinFree = @($Machine.Volumes | Where-Object { $null -ne $_ } | ForEach-Object { [double]$_.PercentLivre } | Sort-Object | Select-Object -First 1)
        $Net = 'Não testada'
        if ($null -ne $Machine.Conectividade) {
            $Net = 'Atenção'
            if (([string]$Machine.Conectividade.Conclusao).StartsWith('Conectividade OK', [StringComparison]::Ordinal)) {
                $Net = 'OK'
            }
        }
        $Status = 'OK'
        if ($Alerts.Count -gt 0) { $Status = 'ATENCAO' }
        [pscustomobject][ordered]@{
            Maquina       = $Machine.Maquina
            Windows       = [string]$Machine.Sistema.Sistema
            MemoriaGB     = $Machine.Sistema.MemoriaGB
            MenorLivre    = $(if ($MinFree.Count -gt 0) { $MinFree[0] } else { $null })
            Conectividade = $Net
            Pontos        = $Alerts.Count
            Situacao      = $Status
        }
    }

    $AllAlerts = foreach ($Machine in $Machines) {
        foreach ($Alert in @(Get-SDAlertList -Summary $Machine)) {
            [pscustomobject][ordered]@{
                Maquina      = $Machine.Maquina
                Area         = $Alert.Area
                Mensagem     = $Alert.Mensagem
                Recomendacao = $Alert.Recomendacao
            }
        }
    }
    $AllAlerts = @($AllAlerts)

    $Grouped = @($AllAlerts | Group-Object -Property Recomendacao | Sort-Object -Property Count -Descending | ForEach-Object {
            [pscustomobject][ordered]@{
                Recomendacao = $_.Name
                Maquinas     = (@($_.Group | ForEach-Object { $_.Maquina } | Select-Object -Unique) -join ', ')
            }
        })

    $Body = New-Object System.Text.StringBuilder
    $WithIssues = @($Overview | Where-Object { $_.Pontos -gt 0 }).Count
    if ($WithIssues -eq 0) {
        [void]$Body.AppendFormat('<section class="resumo ok"><h2>Resumo</h2><p>{0} máquina(s) analisada(s), nenhum ponto de atenção encontrado.</p></section>', $Machines.Count)
    }
    else {
        [void]$Body.AppendFormat('<section class="resumo alerta"><h2>Resumo</h2><p>{0} máquina(s) analisada(s); {1} com pontos de atenção, somando {2} ponto(s).</p>',
            $Machines.Count, $WithIssues, $AllAlerts.Count)
        [void]$Body.Append('<h3>O que fazer</h3>')
        [void]$Body.Append((ConvertTo-SDHtmlTable -Rows $Grouped))
        [void]$Body.Append('</section>')
    }

    [void]$Body.Append('<h2>Visão geral das máquinas</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows @($Overview)))

    [void]$Body.Append('<h2>Pontos de atenção por máquina</h2>')
    [void]$Body.Append((ConvertTo-SDHtmlTable -Rows $AllAlerts -EmptyText 'Nenhum ponto de atenção.'))

    [void]$Body.Append('<p class="nota">O relatório individual de cada máquina, com os detalhes técnicos, fica na mesma pasta deste arquivo. Diagnóstico somente de leitura: nenhuma configuração do Windows foi alterada. Sem IP, nomes de computador, usuários, nomes de impressora ou mensagens de eventos.</p>')

    $Generated = Get-Date
    $Header = @(
        ('Empresa: {0}' -f $Company.Trim()),
        ('Souzas Desk v{0} | Gerado em {1}' -f (Get-SDVersion), $Generated.ToString('dd/MM/yyyy HH:mm'))
    )
    if (-not [string]::IsNullOrWhiteSpace($Technician)) {
        $Header += ('Responsável: {0}' -f $Technician.Trim())
    }

    $Html = ConvertTo-SDHtmlPage -Title 'Relatório consolidado da empresa' -HeaderLine $Header -Body $Body.ToString()

    $Slug = (ConvertTo-SDPlainText $Company).ToLowerInvariant() -replace '[^a-z0-9]+', '-'
    $Slug = $Slug.Trim('-')
    if ([string]::IsNullOrWhiteSpace($Slug)) { $Slug = 'empresa' }
    if ($Slug.Length -gt 40) { $Slug = $Slug.Substring(0, 40).Trim('-') }

    $Folder = Initialize-SDReportFolder -DataFolder $DataFolder
    $Path = Join-Path $Folder ('empresa-{0}-{1}.html' -f $Slug, (Get-SDTimestamp $Generated))
    [System.IO.File]::WriteAllText($Path, $Html, (New-Object System.Text.UTF8Encoding($false)))
    return $Path
}

Export-ModuleMember -Function Export-SDHtmlReport, Export-SDCompanyReport, Get-SDSavedDiagnostic
